import Accelerate
import OSLog
import SwiftUI
import os
import GHealthCore

// The inner screens' and sheets' background on art styles (background-spec.md §15.5): the day's Home art,
// blurred again, levelled so its brightest pixel sits at `Goop.Echo.cap`, and held still behind the scroll content.

/// Makes the echo from the art's blurred card copy.
enum GoopEcho {
    /// Extra blur on top of the σ 24 pt card copy, in points.
    nonisolated static let blurRadius: CGFloat = 40
    /// The echo is drawn at 1/8 of the screen's pixel size.
    nonisolated static let downsampleFactor: CGFloat = 8

    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

    private static let linear: [Double] = (0...255).map { index in
        let value = Double(index) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    nonisolated static func pixelSize(screen: CGSize, scale: CGFloat) -> (width: Int, height: Int) {
        (max(1, Int((screen.width * scale / downsampleFactor).rounded())),
         max(1, Int((screen.height * scale / downsampleFactor).rounded())))
    }

    struct Rendered: Sendable {
        let image: CGImage
        let accent: EchoAccent.RGB?
    }

    static let classicAccent: Color = accentColor(EchoAccent.color(average: .init(hex: EchoAccent.sheetFillHex)))

    static func accentColor(_ rgb: EchoAccent.RGB?) -> Color {
        guard let rgb else { return Goop.Color.text1 }
        return Color(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }

    static func averageSRGB(of pixels: [UInt8]) -> EchoAccent.RGB {
        let count = pixels.count / 4
        guard count > 0 else { return .init(red: 0, green: 0, blue: 0) }
        var red = 0.0, green = 0.0, blue = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            red += linear[Int(pixels[index])]
            green += linear[Int(pixels[index + 1])]
            blue += linear[Int(pixels[index + 2])]
        }
        func encode(_ value: Double) -> Double {
            value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
        }
        let n = Double(count)
        return EchoAccent.RGB(red: encode(red / n), green: encode(green / n), blue: encode(blue / n))
    }

    static func make(from blurred: CGImage, target: GoopEchoTarget, cap: Double = Goop.Echo.cap) -> CGImage? {
        makeRendered(from: blurred, target: target, cap: cap)?.image
    }

    static func makeRendered(from blurred: CGImage, target: GoopEchoTarget, cap: Double = Goop.Echo.cap) -> Rendered? {
        makeRendered(from: blurred, artSize: target.artSize, screenSize: target.screenSize, scale: target.scale,
                     grey: target.key.grey, cap: cap)
    }

    /// The top screen of `blurred`, at 1/8 of the screen's pixels, blurred σ 40 pt, without colour when `grey`,
    /// and scaled so its brightest pixel's relative luminance is at most `cap`.
    static func make(from blurred: CGImage, artSize: CGSize, screenSize: CGSize, scale: CGFloat,
                     grey: Bool, cap: Double = Goop.Echo.cap) -> CGImage? {
        makeRendered(from: blurred, artSize: artSize, screenSize: screenSize, scale: scale, grey: grey, cap: cap)?.image
    }

    static func makeRendered(from blurred: CGImage, artSize: CGSize, screenSize: CGSize, scale: CGFloat,
                             grey: Bool, cap: Double = Goop.Echo.cap) -> Rendered? {
        guard !Task.isCancelled, artSize.height > 0, screenSize.width > 0, screenSize.height > 0, scale > 0 else { return nil }
        #if DEBUG
        GoopSceneCounter.recordMake()
        let clock = ContinuousClock()
        let start = clock.now
        #endif
        let (width, height) = pixelSize(screen: screenSize, scale: scale)
        let space = colorSpace
        let rowsPerPoint = CGFloat(blurred.height) / artSize.height
        let rows = min(blurred.height, max(1, Int((screenSize.height * rowsPerPoint).rounded(.up))))
        guard let top = blurred.cropping(to: CGRect(x: 0, y: 0, width: blurred.width, height: rows)) else { return nil }
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let canvas = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                         bytesPerRow: width * 4, space: space,
                                         bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            canvas.interpolationQuality = .high
            canvas.draw(top, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn, !Task.isCancelled else { return nil }
        // σ 40 pt as three box passes (a close Gaussian), edges extended so the frame doesn't darken.
        let sigma = Double(blurRadius * CGFloat(width) / screenSize.width)
        soften(&pixels, width: width, height: height, sigma: sigma)
        if grey { removeColour(&pixels) }
        let level = self.level(&pixels, cap: cap)
        let accent = EchoAccent.color(average: averageSRGB(of: pixels))
        guard !Task.isCancelled, let provider = CGDataProvider(data: Data(pixels) as CFData),
              let echo = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                                 space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                 provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        #if DEBUG
        let elapsed = start.duration(to: clock.now).components
        let milliseconds = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
        Logger(subsystem: "io.ghealth.app", category: "InnerEcho")
            .info("Inner echo made \(width, privacy: .public)x\(height, privacy: .public) in \(milliseconds, privacy: .public) ms, level \(level, privacy: .public)")
        #endif
        return Rendered(image: echo, accent: accent)
    }

    /// Three box blurs whose combined spread matches a Gaussian of `sigma` pixels.
    private static func soften(_ pixels: inout [UInt8], width: Int, height: Int, sigma: Double) {
        let side = max(1, Int((sqrt(4 * sigma * sigma + 1)).rounded()) | 1)
        var scratch = [UInt8](repeating: 0, count: pixels.count)
        pixels.withUnsafeMutableBytes { source in
            scratch.withUnsafeMutableBytes { target in
                var a = vImage_Buffer(data: source.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
                var b = vImage_Buffer(data: target.baseAddress, height: vImagePixelCount(height), width: vImagePixelCount(width), rowBytes: width * 4)
                let flags = vImage_Flags(kvImageEdgeExtend)
                for pass in 0..<3 {
                    if pass % 2 == 0 {
                        vImageBoxConvolve_ARGB8888(&a, &b, nil, 0, 0, UInt32(side), UInt32(side), nil, flags)
                    } else {
                        vImageBoxConvolve_ARGB8888(&b, &a, nil, 0, 0, UInt32(side), UInt32(side), nil, flags)
                    }
                }
            }
        }
        pixels = scratch
    }

    static func luminance(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> Double {
        0.2126 * linear[Int(r)] + 0.7152 * linear[Int(g)] + 0.0722 * linear[Int(b)]
    }

    private static func removeColour(_ pixels: inout [UInt8]) {
        for index in stride(from: 0, to: pixels.count, by: 4) {
            let grey = GoopArtworkPixels.encode(luminance(pixels[index], pixels[index + 1], pixels[index + 2]))
            pixels[index] = grey
            pixels[index + 1] = grey
            pixels[index + 2] = grey
        }
    }

    private static func table(_ factor: Double) -> [UInt8] {
        (0...255).map { UInt8(min(255, (Double($0) * factor).rounded())) }
    }

    private static func peak(_ pixels: [UInt8], indices: [Int], table: [UInt8]) -> Double {
        var worst = 0.0
        for index in indices {
            worst = max(worst, luminance(table[Int(pixels[index])], table[Int(pixels[index + 1])], table[Int(pixels[index + 2])]))
        }
        return worst
    }

    /// Scales every sRGB value by the largest factor that keeps the brightest pixel at or under `cap`, and returns it.
    @discardableResult
    private static func level(_ pixels: inout [UInt8], cap: Double) -> Double {
        let count = pixels.count / 4
        guard count > 0 else { return 1 }
        // The brightest 1% decide the factor (found with one histogram pass); the whole image is checked after.
        let bins = 1024
        var lums = [Double](repeating: 0, count: count)
        var peakLum = 0.0
        for pixel in 0..<count {
            let index = pixel * 4
            let value = luminance(pixels[index], pixels[index + 1], pixels[index + 2])
            lums[pixel] = value
            peakLum = max(peakLum, value)
        }
        guard peakLum > 0 else { return 1 }
        var histogram = [Int](repeating: 0, count: bins)
        for value in lums { histogram[min(bins - 1, Int(value / peakLum * Double(bins - 1)))] += 1 }
        var threshold = bins - 1
        var seen = histogram[threshold]
        while threshold > 0, seen < max(1, count / 100) {
            threshold -= 1
            seen += histogram[threshold]
        }
        let floor = Double(threshold) / Double(bins - 1) * peakLum
        let candidates = (0..<count).filter { lums[$0] >= floor }.map { $0 * 4 }
        let all = Array(stride(from: 0, to: pixels.count, by: 4))
        var low = 0.0
        var high = 16.0
        for _ in 0..<32 {
            let middle = (low + high) / 2
            if peak(pixels, indices: candidates, table: table(middle)) <= cap { low = middle } else { high = middle }
        }
        var factor = low
        var scale = table(factor)
        while factor > 0, peak(pixels, indices: all, table: scale) > cap {
            factor *= 0.995
            scale = table(factor)
        }
        for index in all {
            pixels[index] = scale[Int(pixels[index])]
            pixels[index + 1] = scale[Int(pixels[index + 1])]
            pixels[index + 2] = scale[Int(pixels[index + 2])]
            pixels[index + 3] = 255
        }
        return factor
    }
}

#if DEBUG
enum GoopSceneCounter {
    private static let lock = OSAllocatedUnfairLock(initialState: (makes: 0, draws: 0))

    static var makes: Int { lock.withLock { $0.makes } }
    static var draws: Int { lock.withLock { $0.draws } }

    static func reset() { lock.withLock { $0 = (0, 0) } }
    static func recordMake() { lock.withLock { $0.makes += 1 } }
    static func recordDraw() { lock.withLock { $0.draws += 1 } }
}
#endif

/// One echo: the style and day it comes from, the art it was made from, and its pixel size.
struct GoopSceneKey: Hashable, Sendable {
    let style: GoopHomeStyle
    let date: String
    let artID: String
    let grey: Bool
    let width: Int
    let height: Int
}

struct GoopEchoTarget: Equatable, Sendable {
    let key: GoopSceneKey
    let artSize: CGSize
    let screenSize: CGSize
    let scale: CGFloat

    /// No-data looks draw the echo without colour (The Missing-Is-Grey Rule), and so do stale values on the styles
    /// drawn from data. Aurora uses no health data, so it keeps its tint when values are stale (§15.9).
    static func isGrey(style: GoopHomeStyle, glass: Goop.CardGlass, stale: Bool) -> Bool {
        glass.tintSource == nil || (stale && style != .aurora)
    }

    struct Builder {
        let style: GoopHomeStyle
        let date: String
        let stale: Bool
        let artSize: CGSize
        let screenSize: CGSize
        let scale: CGFloat

        func target(artID: String, glass: Goop.CardGlass) -> GoopEchoTarget {
            let (width, height) = GoopEcho.pixelSize(screen: screenSize, scale: scale)
            return GoopEchoTarget(
                key: GoopSceneKey(style: style, date: date, artID: artID,
                                  grey: GoopEchoTarget.isGrey(style: style, glass: glass, stale: stale), width: width, height: height),
                artSize: artSize, screenSize: screenSize, scale: scale)
        }
    }
}

/// What the store renders when Home hasn't drawn the day yet.
enum GoopSceneSource: Sendable {
    case art(GoopArtworkRequest)
    case glow(band: Band3?, seed: UInt64, dialY: CGFloat, fade: GoopArtworkFade)
}

/// The echoes for the selected day and its neighbours, shared by every inner screen and sheet. Owned by `GoopTabs`.
@MainActor @Observable
final class GoopSceneStore {
    private(set) var echoes: [GoopSceneKey: CGImage] = [:]
    private(set) var accents: [GoopSceneKey: Color] = [:]
    @ObservationIgnored private var pending: [GoopSceneKey: Task<GoopEcho.Rendered?, Never>] = [:]

    func echo(for key: GoopSceneKey) -> CGImage? { echoes[key] }
    func accent(for key: GoopSceneKey) -> Color? { accents[key] }

    /// Home's path: the art and its blurred copy already exist, so only the echo step runs.
    func publish(blurred: CGImage, for target: GoopEchoTarget) async {
        await make(target) { GoopEcho.makeRendered(from: blurred, target: target) }
    }

    /// The inner screens' path: render the day's art once off the main actor, keep only the echo.
    func render(_ source: GoopSceneSource, for target: GoopEchoTarget) async {
        guard echoes[target.key] == nil else { return }
        if let task = pending[target.key] { _ = await task.value; return }
        switch source {
        case .art(let request):
            await make(target) { request.render()?.blurred.flatMap { GoopEcho.makeRendered(from: $0, target: target) } }
        case .glow(let band, let seed, let dialY, let fade):
            guard let quarter = GoopArtworkBlur.renderGlowQuarter(palette: GoopArtRecipe.glowPalette(band), seed: seed,
                                                                  size: target.artSize, dialY: dialY, scale: target.scale)
            else { return }
            await make(target) {
                GoopArtworkBlur.blur(image: quarter, size: target.artSize, scale: target.scale, fade: fade)
                    .flatMap { GoopEcho.makeRendered(from: $0, target: target) }
            }
        }
    }

    private func make(_ target: GoopEchoTarget, job: @escaping @Sendable () -> GoopEcho.Rendered?) async {
        let key = target.key
        guard echoes[key] == nil else { return }
        if let task = pending[key] { _ = await task.value; return }
        let task = Task.detached(priority: .utility) { job() }
        pending[key] = task
        let rendered = await task.value
        pending[key] = nil
        guard let rendered else { return }
        echoes[key] = rendered.image
        accents[key] = GoopEcho.accentColor(rendered.accent)
        prune(around: key)
    }

    /// Keeps the echoes of `key`'s style and size for its day and the two days beside it.
    private func prune(around key: GoopSceneKey) {
        let dates: Set = [key.date, GoopFormat.addingDays(-1, to: key.date), GoopFormat.addingDays(1, to: key.date)]
        echoes = echoes.filter { other, _ in
            other.style == key.style && other.width == key.width && other.height == key.height && dates.contains(other.date)
        }
        accents = accents.filter { echoes[$0.key] != nil }
    }
}

/// What a card over the echo draws: its style's veil at `innerVeilOpacity`, or the tinted fills under Reduce Transparency.
struct GoopInnerCard: Equatable {
    let glass: Goop.CardGlass
    let reduceTransparency: Bool
}

/// The echo under an inner screen or sheet, for a surface that must be opaque over scrolling content yet look like the
/// ground around it: the task sheet's commit bar draws its slice of it (background-spec.md §15.9).
struct GoopInnerEcho: Equatable {
    let key: GoopSceneKey
    let echo: CGImage?
    let base: Color
    let screenSize: CGSize

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.key == rhs.key && lhs.echo === rhs.echo && lhs.base == rhs.base && lhs.screenSize == rhs.screenSize
    }
}

extension EnvironmentValues {
    @Entry var goopInnerCard: GoopInnerCard? = nil
    @Entry var goopInnerEcho: GoopInnerEcho? = nil
    @Entry var goopAccent: Color = GoopEcho.classicAccent
}

/// Fills that sit on the page or on a card. Over the echo they become white lifts that take the scene's hue
/// (background-spec.md §15.6); under Reduce Transparency they lean toward the style's hue; on Classic they're today's.
struct GoopInnerFills {
    let card: GoopInnerCard?

    init(_ card: GoopInnerCard?) { self.card = card }

    private func fill(_ classic: Color, onArt: Color) -> Color {
        guard let card else { return classic }
        return card.reduceTransparency ? GoopCardGround.tinted(classic, glass: card.glass) : onArt
    }

    var chip: Color { fill(Goop.Color.chipFill, onArt: Goop.Color.chipOnArt) }
    var rangeSelected: Color { fill(Goop.Color.rangeSelected, onArt: Goop.Color.rangeSelectedOnArt) }
    var rangeTrack: Color { fill(Goop.Color.rangeTrack, onArt: Goop.Color.rangeTrackOnArt) }
    /// An unlit segment, such as an effort meter bar above the chosen step.
    var segmentOff: Color { fill(Goop.Color.segmentOff, onArt: Goop.Color.rangeSelectedOnArt) }
    /// Chart grid lines: white 9% over the echo (with or without Reduce Transparency), `classic` otherwise.
    func grid(_ classic: Color) -> Color { card == nil ? classic : Goop.Color.gridOnArt }
}

@MainActor enum GoopScreen {
    private static var scene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    }

    static var size: CGSize { scene?.screen.bounds.size ?? CGSize(width: 402, height: 874) }
    static var safeTop: CGFloat { scene?.keyWindow?.safeAreaInsets.top ?? scene?.windows.first?.safeAreaInsets.top ?? 0 }
}

/// The part of the echo behind a surface whose top sits `top` points below the echo's top edge: the same still image,
/// grain and base as the ground, moved up as a layer. Redrawn only when the echo changes; a move is a layer transform.
struct GoopEchoSlice: View, Equatable {
    let echo: GoopInnerEcho
    let top: CGFloat

    var body: some View {
        #if DEBUG
        let _ = GoopSceneCounter.recordDraw()
        #endif
        ZStack(alignment: .top) {
            echo.base
            if let image = echo.echo {
                Image(decorative: image, scale: 1).resizable().interpolation(.high)
                    .frame(width: echo.screenSize.width, height: echo.screenSize.height)
                    .offset(y: -top)
            }
        }
        .overlay {
            if let grain = GoopBackgroundGrain.tile {
                Image(decorative: grain, scale: 1).resizable(resizingMode: .tile)
                    .blendMode(.softLight).opacity(GoopBackgroundGrain.opacity)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The echo, still and full screen, with Home's grain. Redrawn only when the echo changes.
struct GoopEchoBackground: View, Equatable {
    let key: GoopSceneKey
    let echo: CGImage?
    let base: Color
    let screenSize: CGSize
    let animates: Bool

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.key == rhs.key && lhs.echo === rhs.echo && lhs.base == rhs.base
            && lhs.screenSize == rhs.screenSize && lhs.animates == rhs.animates
    }

    var body: some View {
        #if DEBUG
        let _ = GoopSceneCounter.recordDraw()
        #endif
        ZStack(alignment: .top) {
            base
            if let echo {
                Image(decorative: echo, scale: 1).resizable().interpolation(.high)
                    .frame(width: screenSize.width, height: screenSize.height)
                    .id(key)
                    .transition(.opacity)
            }
        }
        .overlay {
            if let grain = GoopBackgroundGrain.tile {
                Image(decorative: grain, scale: 1).resizable(resizingMode: .tile)
                    .blendMode(.softLight).opacity(GoopBackgroundGrain.opacity)
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .top)
        .clipped()
        .animation(animates ? .easeInOut(duration: 0.6) : nil, value: key)
        .animation(animates ? .easeInOut(duration: 0.6) : nil, value: echo != nil)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

enum GoopScenePlacement { case page, sheet }

/// Puts an inner screen or sheet on the echo when the style draws art, or on `classic` (today's ground) when it doesn't.
struct GoopInnerSceneModifier<Classic: View>: ViewModifier {
    let placement: GoopScenePlacement
    let classic: Classic

    @Environment(AppModel.self) private var model
    @Environment(GoopSceneStore.self) private var store: GoopSceneStore?
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @AppStorage(GoopHomeStyle.preference) private var background = GoopHomeStyle.defaultStyle
    @State private var strainRows: GoopStrainWeek.Fetched?
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

    private struct Resolved {
        let target: GoopEchoTarget
        let source: GoopSceneSource
        let card: GoopInnerCard
        let base: Color
        let strainFetch: GoopStrainWeek.HistoryRequest?
    }

    @ViewBuilder func body(content: Content) -> some View {
        let scene = resolve()
        let styled = content
            .environment(\.goopInnerCard, scene?.card)
            .environment(\.goopInnerEcho, scene.map {
                GoopInnerEcho(key: $0.target.key, echo: store?.echo(for: $0.target.key), base: $0.base,
                              screenSize: $0.target.screenSize)
            })
            .environment(\.goopAccent, scene.map { store?.accent(for: $0.target.key) ?? Goop.Color.text1 } ?? GoopEcho.classicAccent)
            .task(id: scene?.target.key) {
                guard let scene, let store else { return }
                await store.render(scene.source, for: scene.target)
            }
            .task(id: scene?.strainFetch) {
                guard let request = scene?.strainFetch, let rows = await GoopStrainWeek.fetch(request, model: model) else { return }
                strainRows = rows
            }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
                lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        switch placement {
        case .page: styled.background { ground(scene) }
        case .sheet: styled.presentationBackground { ground(scene) }
        }
    }

    @ViewBuilder private func ground(_ scene: Resolved?) -> some View {
        if let scene {
            GoopEchoBackground(key: scene.target.key, echo: store?.echo(for: scene.target.key), base: scene.base,
                               screenSize: scene.target.screenSize, animates: !(reduceMotion || lowPower))
                .equatable()
        } else {
            classic
        }
    }

    private var reducesTransparency: Bool {
        if reduceTransparency { return true }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-GHealthReduceTransparency") { return true }
        #endif
        return false
    }

    private func resolve() -> Resolved? {
        guard store != nil else { return nil }
        let style = GoopHomeStyle.visible(background, contrast: contrast)
        guard style != .classic else { return nil }
        let day = GoopHomeBackgroundDay(model: model)
        let recipe = GoopArtRecipe(style: style, day: day, screenSize: GoopScreen.size)
        let dialY = GoopScreen.safeTop + GoopHomeHeader.rowHeight + GoopHomeHeader.topPadding + GoopHomeDialLayout.center
        let builder = GoopEchoTarget.Builder(style: style, date: day.date, stale: model.valuesOpacity < 1,
                                             artSize: recipe.artSize, screenSize: recipe.screenSize, scale: displayScale)
        var glass = recipe.cardGlass
        var strainFetch: GoopStrainWeek.HistoryRequest?
        let source: GoopSceneSource
        let artID: String
        switch style {
        case .glow:
            source = .glow(band: day.recoveryBand, seed: day.seed, dialY: dialY, fade: recipe.artworkFade)
            artID = recipe.glowArtID(dialY: dialY, scale: displayScale)
        case .contour:
            let week = GoopStrainWeek(model: model, date: day.date, fetched: strainRows)
            glass = week.glass
            strainFetch = week.fetchRequest(model: model)
            let request = recipe.request(.contour(week.values), scale: displayScale, glass: glass)
            source = .art(request)
            artID = request.backdropID
        default:
            let request = recipe.request(recipe.source(dialY: dialY), scale: displayScale)
            source = .art(request)
            artID = request.backdropID
        }
        let target = builder.target(artID: artID, glass: glass)
        let innerGlass: Goop.CardGlass = target.key.grey ? .missing(veilOpacity: Goop.CardGlass.innerVeilOpacity) : .inner(glass)
        return Resolved(target: target, source: source,
                        card: GoopInnerCard(glass: innerGlass, reduceTransparency: reducesTransparency),
                        base: target.key.grey ? Goop.Color.backgroundHomeBase : recipe.top,
                        strainFetch: strainFetch)
    }
}

extension View {
    /// The inner-screen ground: the echo on art styles, `classic` on Classic and under Increase Contrast.
    func goopInnerScene<Classic: View>(_ placement: GoopScenePlacement = .page,
                                       @ViewBuilder classic: () -> Classic) -> some View {
        modifier(GoopInnerSceneModifier(placement: placement, classic: classic()))
    }
}
