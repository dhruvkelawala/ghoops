import CoreImage
import OSLog
import SwiftUI
import os

struct GoopArtworkFade: Hashable, Sendable {
    let top: Color
    let base: Color
    let topOpacity: Double
    let topHold: CGFloat
    let topEnd: CGFloat
    let bottomFade: CGFloat
}

enum GoopArtworkBlur {
    static let radius: CGFloat = 24
    static let downsampleFactor: CGFloat = 4

    private final class ContextBox: @unchecked Sendable {
        let colorSpace: CGColorSpace
        let ciContext: CIContext

        init() {
            let space = CGColorSpace(name: CGColorSpace.sRGB)!
            colorSpace = space
            ciContext = CIContext(options: [.workingColorSpace: space, .outputColorSpace: space])
        }
    }

    private static let shared = ContextBox()

    /// The Core Image context the card copy is blurred in; the inner echo reuses it, so its kernels are already warm.
    static var ciContext: CIContext { shared.ciContext }

    static func blur(image: CGImage, size: CGSize, scale: CGFloat, fade: GoopArtworkFade) -> CGImage? {
        guard !Task.isCancelled, size.width > 0, size.height > 0, scale > 0 else { return nil }
        #if DEBUG
        let clock = ContinuousClock()
        let start = clock.now
        #endif
        let quarterWidth = max(1, Int((size.width * scale / downsampleFactor).rounded(.up)))
        let quarterHeight = max(1, Int((size.height * scale / downsampleFactor).rounded(.up)))
        let space = shared.colorSpace
        guard let canvas = CGContext(data: nil, width: quarterWidth, height: quarterHeight, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: space,
                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: quarterWidth, height: quarterHeight)
        canvas.setFillColor(cgColor(fade.base, alpha: 1))
        canvas.fill(bounds)
        canvas.interpolationQuality = .high
        canvas.draw(image, in: bounds)
        drawFade(fade, height: size.height, in: canvas, bounds: bounds)
        guard !Task.isCancelled, let quarter = canvas.makeImage() else { return nil }

        let quarterScale = CGFloat(quarterWidth) / size.width
        let input = CIImage(cgImage: quarter)
        let extent = input.extent
        let filtered = input
            .clampedToExtent()
            .applyingGaussianBlur(sigma: Double(radius * quarterScale))
            .cropped(to: extent)
        guard !Task.isCancelled,
              let blurred = shared.ciContext.createCGImage(filtered, from: extent, format: .RGBA8, colorSpace: space)
        else { return nil }
        #if DEBUG
        let elapsed = start.duration(to: clock.now).components
        let milliseconds = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
        Logger(subsystem: "io.ghealth.app", category: "HomeArtwork")
            .info("Home artwork blurred \(quarterWidth, privacy: .public)x\(quarterHeight, privacy: .public) in \(milliseconds, privacy: .public) ms")
        #endif
        return blurred
    }

    @MainActor
    static func renderGlowQuarter(palette: Goop.GlowPalette, seed: UInt64, size: CGSize,
                                  dialY: CGFloat, scale: CGFloat) -> CGImage? {
        guard size.width > 0, size.height > 0, scale > 0 else { return nil }
        let view = GoopRecoveryGlow(palette: palette, seed: seed, height: size.height, dialY: dialY)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale / downsampleFactor
        renderer.proposedSize = ProposedViewSize(size)
        renderer.isOpaque = true
        return renderer.cgImage
    }

    private static func drawFade(_ fade: GoopArtworkFade, height: CGFloat, in canvas: CGContext, bounds: CGRect) {
        let colors = [
            cgColor(fade.top, alpha: fade.topOpacity),
            cgColor(fade.top, alpha: fade.topOpacity),
            cgColor(fade.top, alpha: 0),
            cgColor(fade.base, alpha: 0),
            cgColor(fade.base, alpha: 1)
        ] as CFArray
        let locations: [CGFloat] = [
            0,
            min(1, max(0, fade.topHold / height)),
            min(1, max(0, fade.topEnd / height)),
            min(1, max(0, 1 - fade.bottomFade)),
            1
        ]
        guard let gradient = CGGradient(colorsSpace: shared.colorSpace, colors: colors, locations: locations) else { return }
        // Unflipped CGContext: y = maxY is the top edge, y = 0 is the bottom edge.
        canvas.drawLinearGradient(gradient, start: CGPoint(x: 0, y: bounds.maxY), end: CGPoint(x: 0, y: 0), options: [])
    }

    private static func cgColor(_ color: Color, alpha: Double) -> CGColor {
        let raw = color.cgColor ?? CGColor(colorSpace: shared.colorSpace, components: [0, 0, 0, 1])!
        let converted = raw.converted(to: shared.colorSpace, intent: .defaultIntent, options: nil) ?? raw
        return converted.copy(alpha: CGFloat(alpha)) ?? converted
    }
}

struct GoopRenderedBackdrop: Equatable {
    let id: String
    let blurred: CGImage
    let glass: Goop.CardGlass
    let base: Color
    let artSize: CGSize

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.blurred === rhs.blurred && lhs.glass == rhs.glass
            && lhs.base == rhs.base && lhs.artSize == rhs.artSize
    }
}

@MainActor @Observable
final class GoopHomeBackdropState {
    private(set) var rendered: GoopRenderedBackdrop?
    private(set) var owner: GoopHomeStyle?

    func rendered(for style: GoopHomeStyle) -> GoopRenderedBackdrop? {
        owner == style ? rendered : nil
    }

    func update(_ backdrop: GoopRenderedBackdrop, owner: GoopHomeStyle) {
        self.owner = owner
        rendered = backdrop
    }

    func clear(owner: GoopHomeStyle? = nil) {
        if let owner, self.owner != owner { return }
        self.owner = nil
        rendered = nil
    }
}

struct GoopCardBackdrop: Equatable {
    let artworkID: String
    let blurred: CGImage?
    let glass: Goop.CardGlass
    let base: Color
    let artOrigin: CGPoint
    let artSize: CGSize
    let coordinateSpace: String
    let animates: Bool
    let reduceTransparency: Bool

    var fade: Animation? { animates ? .easeInOut(duration: 0.6) : nil }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.artworkID == rhs.artworkID && lhs.blurred === rhs.blurred
            && lhs.glass == rhs.glass && lhs.base == rhs.base
            && lhs.artOrigin == rhs.artOrigin && lhs.artSize == rhs.artSize
            && lhs.coordinateSpace == rhs.coordinateSpace
            && lhs.animates == rhs.animates
            && lhs.reduceTransparency == rhs.reduceTransparency
    }
}

extension EnvironmentValues {
    @Entry var goopCardBackdrop: GoopCardBackdrop? = nil
}

#if DEBUG
enum GoopCardGroundCounter {
    private static let lock = OSAllocatedUnfairLock(initialState: 0)

    static var draws: Int { lock.withLock { $0 } }

    static func reset() { lock.withLock { $0 = 0 } }

    static func record() { lock.withLock { $0 += 1 } }
}
#endif

struct GoopCardGround: View {
    /// `contributor` is the notched card, `insight` the insight card (no rim; it keeps its gradient border),
    /// `row` a list row, picker or the notes field, `zoneRow` a heart-rate zone row, `bar` a task sheet's commit bar.
    enum Kind { case monitor, tile, card, activities, contributor, insight, row, zoneRow, bar }

    /// How far the notched card's notch rises above its frame.
    nonisolated static let notchHeight: CGFloat = 9

    nonisolated static let blurRadius: CGFloat = GoopArtworkBlur.radius
    nonisolated static let sheenOpacity: Double = 0.05
    nonisolated static let sheenStop: CGFloat = 0.55
    nonisolated static let rimWidth: CGFloat = 1
    nonisolated static let rimStops: [(location: CGFloat, opacity: Double)] = [(0, 0.34), (0.30, 0.10), (1, 0.04)]
    nonisolated static let groundLuminanceCap: Double = 0.036
    nonisolated static let tintMix: Double = 0.45
    nonisolated static let contentSpace = "goop-home-card-content"
    nonisolated static let scrollSpace = "goop-home-card-scroll"

    let kind: Kind
    let radius: CGFloat

    @Environment(\.goopCardBackdrop) private var backdrop
    @Environment(\.goopInnerCard) private var innerCard
    @State private var cardOrigin: CGPoint = .zero

    @ViewBuilder var body: some View {
        if let backdrop {
            if backdrop.reduceTransparency {
                tintedGround(backdrop.glass)
            } else {
                glassGround(backdrop)
            }
        } else if let innerCard {
            if innerCard.reduceTransparency {
                tintedGround(innerCard.glass)
            } else {
                GoopInnerCardCanvas(glass: kind == .insight ? innerCard.glass.withoutRim : innerCard.glass,
                                    radius: radius, notched: kind == .contributor)
                    .equatable()
                    .padding(.top, kind == .contributor ? -Self.notchHeight : 0)
                    .accessibilityHidden(true)
            }
        } else {
            classicGround
        }
    }

    @ViewBuilder private var classicGround: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        switch kind {
        case .monitor: shape.fill(Goop.Gradient.monitor)
        case .tile: shape.fill(Goop.Gradient.tile)
        case .card: shape.fill(Goop.Gradient.card)
        case .activities: shape.fill(Goop.Color.activitiesFill)
        case .contributor: GoopNotchShape().fill(Goop.Gradient.contributorFill)
        case .insight: shape.fill(Goop.Gradient.insightFill)
        case .row: shape.fill(Goop.Color.controlFill)
        case .zoneRow: shape.fill(Goop.Color.zoneRowFill)
        case .bar: shape.fill(Goop.Color.sheetBottom)
        }
    }

    @ViewBuilder private func tintedGround(_ glass: Goop.CardGlass) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        switch kind {
        case .monitor:
            shape.fill(LinearGradient(colors: [Self.tinted(Goop.Color.monitorTop, glass: glass),
                                               Self.tinted(Goop.Color.monitorBottom, glass: glass)],
                                      startPoint: .top, endPoint: .bottom))
        case .tile:
            shape.fill(LinearGradient(colors: [Self.tinted(Goop.Color.tileTop, glass: glass),
                                               Self.tinted(Goop.Color.tileBottom, glass: glass)],
                                      startPoint: .top, endPoint: .bottom))
        case .card:
            shape.fill(LinearGradient(colors: [Self.tinted(Goop.Color.cardTop, glass: glass),
                                               Self.tinted(Goop.Color.cardBottom, glass: glass)],
                                      startPoint: .top, endPoint: .bottom))
        case .activities:
            shape.fill(Self.tinted(Goop.Color.activitiesFill, glass: glass))
        case .contributor:
            GoopNotchShape().fill(LinearGradient(colors: [Self.tinted(Goop.Color.contributorFillTop, glass: glass),
                                                          Self.tinted(Goop.Color.contributorFillBottom, glass: glass)],
                                                 startPoint: .top, endPoint: .bottom))
        case .insight:
            shape.fill(LinearGradient(colors: [Self.tinted(Goop.Color.insightFillTop, glass: glass),
                                               Self.tinted(Goop.Color.insightFillBottom, glass: glass)],
                                      startPoint: .top, endPoint: .bottom))
        case .row:
            shape.fill(Self.tinted(Goop.Color.controlFill, glass: glass))
        case .zoneRow:
            shape.fill(Self.tinted(Goop.Color.zoneRowFill, glass: glass))
        case .bar:
            shape.fill(Self.tinted(Goop.Color.sheetBottom, glass: glass))
        }
    }

    private func glassGround(_ backdrop: GoopCardBackdrop) -> some View {
        ZStack {
            GoopCardCanvas(backdrop: backdrop, origin: cardOrigin, radius: radius)
                .equatable()
                .id(backdrop.artworkID)
                .transition(.opacity)
        }
        .animation(backdrop.fade, value: backdrop.artworkID)
        .onGeometryChange(for: CGPoint.self) { proxy in
            proxy.frame(in: .named(backdrop.coordinateSpace)).origin
        } action: { newOrigin in
            cardOrigin = newOrigin
        }
        .accessibilityHidden(true)
    }

    static func tinted(_ base: Color, glass: Goop.CardGlass) -> Color {
        guard let toward = glass.tintSource else { return base }
        let a = GoopArtworkPixels.linear(base)
        let b = GoopArtworkPixels.linear(toward)
        let mixed = a * (1 - tintMix) + b * tintMix
        let mixedLum = GoopArtworkPixels.luminance(mixed)
        guard mixedLum > 0 else { return base }
        let scale = GoopArtworkPixels.luminance(a) / mixedLum
        let rescaled = mixed * scale
        let r = Double(GoopArtworkPixels.encode(rescaled.x)) / 255
        let g = Double(GoopArtworkPixels.encode(rescaled.y)) / 255
        let bl = Double(GoopArtworkPixels.encode(rescaled.z)) / 255
        return Color(.sRGB, red: r, green: g, blue: bl, opacity: 1)
    }
}

private struct GoopCardCanvas: View, Equatable {
    let backdrop: GoopCardBackdrop
    let origin: CGPoint
    let radius: CGFloat

    var body: some View {
        Canvas { context, size in
            #if DEBUG
            GoopCardGroundCounter.record()
            #endif
            let rect = CGRect(origin: .zero, size: size)
            let shape = Path(roundedRect: rect, cornerRadius: radius)
            var clipped = context
            clipped.clip(to: shape)
            clipped.fill(Path(rect), with: .color(backdrop.base))
            if let blurred = backdrop.blurred {
                let artRect = CGRect(
                    x: backdrop.artOrigin.x - origin.x,
                    y: backdrop.artOrigin.y - origin.y,
                    width: backdrop.artSize.width,
                    height: backdrop.artSize.height
                )
                if artRect.intersects(rect) {
                    clipped.draw(Image(decorative: blurred, scale: 1), in: artRect)
                }
            }
            GoopCardGlassLayers.draw(backdrop.glass, in: context, clipped: clipped, size: size, radius: radius)
        }
    }
}

/// The veil, the top sheen and the rim light that Home's cards and the cards over the echo share.
enum GoopCardGlassLayers {
    /// `outline` is a shape that isn't a rounded rectangle, such as the notched card; its rim is stroked inside it.
    static func draw(_ glass: Goop.CardGlass, in context: GraphicsContext, clipped: GraphicsContext, size: CGSize,
                     radius: CGFloat, outline: Path? = nil) {
        let rect = CGRect(origin: .zero, size: size)
        let cover = rect.insetBy(dx: 0, dy: -GoopCardGround.notchHeight)
        clipped.fill(Path(cover), with: .color(glass.veil.opacity(glass.veilOpacity)))
        let sheen = Gradient(stops: [
            .init(color: Goop.Color.text1.opacity(GoopCardGround.sheenOpacity), location: 0),
            .init(color: Goop.Color.text1.opacity(0), location: GoopCardGround.sheenStop)
        ])
        clipped.fill(Path(cover), with: .linearGradient(sheen, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

        if let rim = glass.rim, let outline {
            let rimGradient = Gradient(stops: GoopCardGround.rimStops.map {
                .init(color: rim.opacity($0.opacity), location: $0.location)
            })
            clipped.stroke(outline, with: .linearGradient(rimGradient, startPoint: CGPoint(x: 0, y: -GoopCardGround.notchHeight),
                                                          endPoint: CGPoint(x: 0, y: size.height)),
                           lineWidth: GoopCardGround.rimWidth * 2)
        } else if let rim = glass.rim {
            let inset = GoopCardGround.rimWidth / 2
            let rimRect = rect.insetBy(dx: inset, dy: inset)
            let rimPath = Path(roundedRect: rimRect, cornerRadius: max(0, radius - inset))
            let rimGradient = Gradient(stops: GoopCardGround.rimStops.map {
                .init(color: rim.opacity($0.opacity), location: $0.location)
            })
            context.stroke(rimPath,
                           with: .linearGradient(rimGradient, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)),
                           lineWidth: GoopCardGround.rimWidth)
        }
    }
}

/// A card over the echo: no slice and no blur, because the echo under it is already blurred.
private struct GoopInnerCardCanvas: View, Equatable {
    let glass: Goop.CardGlass
    let radius: CGFloat
    let notched: Bool

    var body: some View {
        Canvas { context, size in
            #if DEBUG
            GoopCardGroundCounter.record()
            #endif
            if notched {
                // The frame starts at the notch's tip; the card body starts `notchHeight` below it.
                var card = context
                card.translateBy(x: 0, y: GoopCardGround.notchHeight)
                let body = CGSize(width: size.width, height: size.height - GoopCardGround.notchHeight)
                let notch = GoopNotchShape().path(in: CGRect(origin: .zero, size: body))
                var clipped = card
                clipped.clip(to: notch)
                GoopCardGlassLayers.draw(glass, in: card, clipped: clipped, size: body, radius: radius, outline: notch)
            } else {
                let rect = CGRect(origin: .zero, size: size)
                var clipped = context
                clipped.clip(to: Path(roundedRect: rect, cornerRadius: radius))
                GoopCardGlassLayers.draw(glass, in: context, clipped: clipped, size: size, radius: radius)
            }
        }
    }
}

/// A surface one step up from its ground: `classic` on Classic, a 4% white lift (`cardRaise`) on art,
/// and `classic` leaned toward the style's hue under Reduce Transparency.
struct GoopCardRaisedGround: View {
    let radius: CGFloat
    var classic: Color = Goop.Color.activityRow

    @Environment(\.goopCardBackdrop) private var backdrop
    @Environment(\.goopInnerCard) private var innerCard

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        if let glass = backdrop?.glass ?? innerCard?.glass {
            if backdrop?.reduceTransparency ?? innerCard?.reduceTransparency ?? false {
                shape.fill(GoopCardGround.tinted(classic, glass: glass))
            } else {
                shape.fill(Goop.Color.cardRaise)
            }
        } else {
            shape.fill(classic)
        }
    }
}
