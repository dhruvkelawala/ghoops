import SwiftUI
import GHealthCore

enum GoopHomeStyle: String, CaseIterable, Identifiable {
    case ridge, currents, contour, aurora, glow, classic

    static let preference = "goop.background"
    static let defaultStyle: Self = .ridge

    var id: Self { self }
    var title: String {
        switch self {
        case .ridge: "Night ridge"
        case .currents: "Currents"
        case .contour: "Strain contours"
        case .aurora: "Aurora"
        case .glow: "Recovery glow"
        case .classic: "Classic"
        }
    }

    static func visible(_ choice: Self, contrast: ColorSchemeContrast) -> Self {
        guard contrast != .increased else { return .classic }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let flag = args.firstIndex(of: "-GHealthBackground"),
           let raw = args.dropFirst(flag + 1).first, let fixture = Self(rawValue: raw) {
            return fixture
        }
        #endif
        return choice
    }
}

struct GoopHomeBackgroundDay {
    let date: String
    let recoveryBand: Band3?
    let ridgeNight: NightRidgeNight?
    let overnightHRV: Double?
    let breathingRate: Double?

    @MainActor init(model: AppModel) {
        date = model.selectedDate.isEmpty ? GoopFormat.dateKey(model.now) : model.selectedDate
        let measured: DayBundle?
        if case .loaded(let selected) = model.bundles[date] { measured = selected }
        else { measured = nil }
        let bundle = model.valuesOpacity == 1 ? measured : nil
        if let recovery = bundle?.day.recovery, recovery.value != nil, !recovery.calibrating,
           !model.sleepScores(on: date).contains("recovery") {
            recoveryBand = recovery.band
        } else {
            recoveryBand = nil
        }
        ridgeNight = bundle.flatMap { NightRidgeNight(sleep: $0.sleep) }
        overnightHRV = bundle?.day.vitals.metrics.hrvRmssd.value.flatMap { $0.isFinite ? $0 : nil }
        breathingRate = measured?.sleep.respiratoryRate?.fullBpm
    }

    @MainActor var seed: UInt64 {
        let day = UInt64(date.filter(\.isNumber)) ?? 0
        var random = GoopBackgroundSeed(state: GoopBackgroundSeed.phone ^ day)
        return random.next()
    }
}

private struct GlowIdentity: Hashable {
    let date: String
    let band: Band3?
}

enum GoopHomeDialLayout {
    static let endInset: CGFloat = 29
    static let wordmarkWidth: CGFloat = 64
    static let wordmarkHeight = wordmarkWidth / 3.75
    static let wordmarkTop: CGFloat = 30
    static let wordmarkBottom: CGFloat = 22
    static let center = wordmarkTop + wordmarkHeight + wordmarkBottom + ScoreRing.Variant.home.diameter / 2
}

/// The art's colours, size, fade and card glass for one style and day. Home draws it; inner screens echo it.
struct GoopArtRecipe {
    static let screenCoverage: CGFloat = 1.25
    static let bottomFade: CGFloat = 0.15

    let style: GoopHomeStyle
    let day: GoopHomeBackgroundDay
    let screenSize: CGSize

    var glowPalette: Goop.GlowPalette { Self.glowPalette(day.recoveryBand) }
    var ridgePalette: Goop.RidgePalette { day.ridgeNight == nil ? .missing : .staged }

    static func glowPalette(_ band: Band3?) -> Goop.GlowPalette {
        switch band {
        case .high: .high
        case .medium: .medium
        case .low: .low
        case .unknown, nil: .missing
        }
    }

    var base: Color {
        switch style {
        case .glow: glowPalette.base
        case .ridge: ridgePalette.base
        case .contour: Goop.Color.contourRamp0
        case .aurora: Goop.Color.auroraSkyBase
        case .currents: Goop.Color.currentsSkyBase
        default: Goop.Color.backgroundHomeBase
        }
    }

    var top: Color {
        switch style {
        case .ridge: ridgePalette.top
        case .aurora: Goop.Color.auroraSkyTop
        case .currents: Goop.Color.currentsSkyTop
        default: base
        }
    }

    var artSize: CGSize {
        let topEnd: CGFloat = style == .ridge ? 96 : 150
        let height = max(screenSize.height * Self.screenCoverage, topEnd / (1 - Self.bottomFade))
        return CGSize(width: screenSize.width, height: height)
    }

    var cardGlass: Goop.CardGlass {
        switch style {
        case .ridge:
            day.ridgeNight == nil ? .ridgeMissing : .ridge
        case .contour:
            .contour
        case .aurora:
            .aurora
        case .currents:
            day.overnightHRV == nil ? .missing(veilOpacity: Goop.CardGlass.currents.veilOpacity) : .currents
        case .glow:
            .glow(day.recoveryBand)
        case .classic:
            .missing(veilOpacity: 0)
        }
    }

    /// Ridge, Currents and Aurora's art input. Currents bends round the Recovery dial at `dialY`.
    func source(dialY: CGFloat) -> GoopArtworkRequest.Source {
        switch style {
        case .ridge: .ridge(day.ridgeNight)
        case .currents: .currents(hrv: day.overnightHRV, dialY: dialY)
        default: .aurora
        }
    }

    @MainActor func request(_ source: GoopArtworkRequest.Source, scale: CGFloat, glass: Goop.CardGlass? = nil) -> GoopArtworkRequest {
        GoopArtworkRequest(source: source, date: day.date, seed: day.seed, size: artSize, scale: scale,
                           fade: artworkFade, glass: glass ?? cardGlass)
    }

    /// Recovery glow has no cached image; this names its render the way `GlowBlurKey` does.
    @MainActor func glowArtID(dialY: CGFloat, scale: CGFloat) -> String {
        GlowBlurKey(date: day.date, band: day.recoveryBand, seed: day.seed,
                    width: Int((artSize.width * scale).rounded(.up)), height: Int((artSize.height * scale).rounded(.up)),
                    dialY: Int(dialY.rounded()), scale: scale).backdropID
    }

    var artworkFade: GoopArtworkFade {
        let ridge = style == .ridge
        return GoopArtworkFade(
            top: top,
            base: base,
            topOpacity: ridge ? 0.90 : 0.94,
            topHold: ridge ? 48 : 72,
            topEnd: ridge ? 96 : 150,
            bottomFade: Self.bottomFade
        )
    }
}

struct GoopHomeArtwork: View {
    let style: GoopHomeStyle
    let day: GoopHomeBackgroundDay
    let screenSize: CGSize
    let startingAbove: CGFloat
    let isHomeVisible: Bool
    var backdropState: GoopHomeBackdropState? = nil

    @Environment(AppModel.self) private var model
    @Environment(GoopSceneStore.self) private var sceneStore: GoopSceneStore?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @AppStorage(GoopHomeMotion.preference) private var motion = GoopHomeMotion.still
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var glowBlurCache = GlowBlurCache()
    private let crossfadeDuration: Double = 0.6

    var recipe: GoopArtRecipe { GoopArtRecipe(style: style, day: day, screenSize: screenSize) }
    var base: Color { recipe.base }
    var artSize: CGSize { recipe.artSize }
    var cardGlass: Goop.CardGlass { recipe.cardGlass }
    var artworkFade: GoopArtworkFade { recipe.artworkFade }
    var animates: Bool { !(reduceMotion || lowPower) }
    var top: Color { recipe.top }
    var avatarGround: Color? {
        switch style {
        case .ridge, .contour, .currents: top
        default: nil
        }
    }
    var batteryGround: Color? { style == .ridge ? top : nil }
    private var fade: Animation? { animates ? .easeInOut(duration: crossfadeDuration) : nil }
    private var breathingRate: Double? {
        guard motion == .breathe, isHomeVisible, !reduceMotion, !lowPower else { return nil }
        return day.breathingRate
    }

    var body: some View {
        let identity = GlowIdentity(date: day.date, band: day.recoveryBand)
        ZStack {
            if style == .glow {
                art.id(identity).transition(.opacity)
            } else {
                art
            }
        }
        .animation(style == .glow ? fade : nil, value: identity)
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .onChange(of: isHomeVisible, initial: true) { _, visible in
            if visible { lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var glowPalette: Goop.GlowPalette { recipe.glowPalette }

    private var art: some View {
        let spec = artworkFade
        let size = artSize
        let height = size.height
        return ZStack {
            base
            GoopArtworkCompositor(artwork: surface(size: size, artworkFade: spec).environment(model), breathsPerMinute: breathingRate)
        }
            .overlay {
                if let grain = GoopBackgroundGrain.tile {
                    Image(decorative: grain, scale: 1).resizable(resizingMode: .tile)
                        .blendMode(.softLight).opacity(GoopBackgroundGrain.opacity)
                }
            }
            .overlay {
                LinearGradient(stops: [
                    .init(color: spec.top.opacity(spec.topOpacity), location: 0),
                    .init(color: spec.top.opacity(spec.topOpacity), location: spec.topHold / height),
                    .init(color: spec.top.opacity(0), location: spec.topEnd / height),
                    .init(color: spec.base.opacity(0), location: 1 - spec.bottomFade),
                    .init(color: spec.base, location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: size.width, height: size.height)
            .offset(y: -startingAbove)
    }

    @ViewBuilder private func surface(size: CGSize, artworkFade: GoopArtworkFade) -> some View {
        let dialY = startingAbove + GoopHomeDialLayout.center
        let echo = sceneStore != nil
            ? GoopEchoTarget.Builder(style: style, date: day.date, stale: model.valuesOpacity < 1,
                                     artSize: size, screenSize: screenSize, scale: displayScale)
            : nil
        if style == .glow {
            let palette = glowPalette
            let glass = Goop.CardGlass.glow(day.recoveryBand)
            let blurKey = GlowBlurKey(date: day.date, band: day.recoveryBand, seed: day.seed,
                                      width: Int((size.width * displayScale).rounded(.up)),
                                      height: Int((size.height * displayScale).rounded(.up)),
                                      dialY: Int(dialY.rounded()), scale: displayScale)
            GoopRecoveryGlow(palette: palette, seed: day.seed, height: size.height, dialY: dialY)
                .drawingGroup(opaque: true, colorMode: .nonLinear)
                .task(id: blurKey) {
                    guard let backdropState else { return }
                    guard let blurred = await glowBlurCache.blurred(for: blurKey, palette: palette, size: size,
                                                                    dialY: dialY, fade: artworkFade),
                          !Task.isCancelled else { return }
                    backdropState.update(
                        GoopRenderedBackdrop(id: blurKey.backdropID, blurred: blurred, glass: glass,
                                             base: artworkFade.base, artSize: size),
                        owner: .glow
                    )
                    if let echo, let sceneStore {
                        await sceneStore.publish(blurred: blurred, for: echo.target(artID: blurKey.backdropID, glass: glass))
                    }
                }
                .onDisappear {
                    glowBlurCache.removeAll()
                    backdropState?.clear(owner: .glow)
                }
        } else if style == .contour {
            GoopStrainArtwork(recipe: recipe, scale: displayScale, fade: fade, backdropState: backdropState, echo: echo)
        } else {
            let request = recipe.request(recipe.source(dialY: dialY), scale: displayScale)
            GoopCachedArtwork(request: request, fade: fade, owner: style, backdropState: backdropState,
                              echo: echo?.target(artID: request.backdropID, glass: request.glass))
        }
    }
}

struct GlowBlurKey: Hashable, Sendable {
    let date: String
    let band: Band3?
    let seed: UInt64
    let width: Int
    let height: Int
    let dialY: Int
    let scale: CGFloat

    var backdropID: String { "glow-\(date)-\(band?.rawValue ?? "none")-\(seed)-\(width)x\(height)-\(dialY)" }
}

@MainActor private final class GlowBlurCache {
    private var frames: [String: (key: GlowBlurKey, image: CGImage)] = [:]
    private var pending: [GlowBlurKey: (id: UUID, task: Task<CGImage?, Never>)] = [:]
    private var selection: GlowBlurKey?

    func blurred(for key: GlowBlurKey, palette: Goop.GlowPalette, size: CGSize,
                 dialY: CGFloat, fade: GoopArtworkFade) async -> CGImage? {
        selection = key
        frames = frames.filter { retains($0.value.key) }
        for pendingKey in pending.keys where !retains(pendingKey) { pending.removeValue(forKey: pendingKey)?.task.cancel() }
        if let frame = frames[key.date], frame.key == key { return frame.image }
        let job: (id: UUID, task: Task<CGImage?, Never>)
        if let existing = pending[key] {
            job = existing
        } else {
            guard let quarter = GoopArtworkBlur.renderGlowQuarter(palette: palette, seed: key.seed, size: size,
                                                                  dialY: dialY, scale: key.scale) else { return nil }
            let scale = key.scale
            let task = Task.detached(priority: .utility) {
                GoopArtworkBlur.blur(image: quarter, size: size, scale: scale, fade: fade)
            }
            job = (UUID(), task)
            pending[key] = job
        }
        let image = await job.task.value
        if pending[key]?.id == job.id {
            pending[key] = nil
            if let image, retains(key) { frames[key.date] = (key, image) }
        }
        return image
    }

    func removeAll() {
        for job in pending.values { job.task.cancel() }
        pending.removeAll()
        frames.removeAll()
        selection = nil
    }

    private func retains(_ key: GlowBlurKey) -> Bool {
        guard let selection else { return false }
        if key.date == selection.date { return key == selection }
        return key.width == selection.width && key.height == selection.height && key.scale == selection.scale
            && (key.date == GoopFormat.addingDays(-1, to: selection.date)
                || key.date == GoopFormat.addingDays(1, to: selection.date))
    }
}

struct GoopRecoveryGlow: View {
    let palette: Goop.GlowPalette
    let seed: UInt64
    let height: CGFloat
    let dialY: CGFloat

    private let meshSide = 4
    private let meshJitter: Float = 0.35
    private let bloomOffset: CGFloat = 3
    private let bloomRadius: CGFloat = 240
    private let poolRadius: CGFloat = 250

    var body: some View {
        let poolCenter = UnitPoint(x: poolX, y: 0.86)
        ZStack {
            palette.base
            mesh.opacity(0.48)
            RadialGradient(stops: [
                .init(color: palette.core, location: 0), .init(color: palette.core, location: 0.20),
                .init(color: palette.mid, location: 0.32), .init(color: palette.deep.opacity(0.85), location: 0.60),
                .init(color: palette.deep.opacity(0), location: 1)
            ], center: UnitPoint(x: 0.5, y: (dialY + bloomOffset) / height), startRadius: 0, endRadius: bloomRadius)
                .scaleEffect(x: 1.25, y: 1)
            RadialGradient(stops: [
                .init(color: palette.mid, location: 0), .init(color: palette.accent.opacity(0.60), location: 0.45),
                .init(color: palette.accent.opacity(0), location: 1)
            ], center: poolCenter, startRadius: 0, endRadius: poolRadius)
                .scaleEffect(x: 1.6, y: 1, anchor: poolCenter)
        }.clipped()
    }

    private var mesh: MeshGradient {
        let edge = meshSide - 1
        var random = GoopBackgroundSeed(state: seed)
        let points = (0..<(meshSide * meshSide)).map { index -> SIMD2<Float> in
            let row = index / meshSide
            let column = index % meshSide
            var point = SIMD2(Float(column), Float(row))
            if row > 0, row < edge, column > 0, column < edge {
                point.x += Float.random(in: -meshJitter...meshJitter, using: &random)
                point.y += Float.random(in: -meshJitter...meshJitter, using: &random)
            }
            return point / Float(edge)
        }
        return MeshGradient(width: meshSide, height: meshSide, points: points, colors: [
            palette.base, palette.deep, palette.base, palette.base,
            palette.deep, palette.mid, palette.accent, palette.base,
            palette.base, palette.accent, palette.deep, palette.deep,
            palette.base, palette.deep, palette.base, palette.base
        ])
    }

    private var poolX: CGFloat {
        var random = GoopBackgroundSeed(state: seed &+ 1)
        return .random(in: 0.28...0.72, using: &random)
    }
}

struct GoopBackgroundSeed: RandomNumberGenerator {
    static let key = "goop.background.seed"
    @MainActor static let phone: UInt64 = {
        let defaults = UserDefaults.standard
        if let stored = defaults.string(forKey: key), let seed = UInt64(stored, radix: 16) { return seed }
        let seed = UInt64.random(in: .min ... .max)
        defaults.set(String(seed, radix: 16), forKey: key)
        return seed
    }()

    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}

enum GoopBackgroundGrain {
    static let side = 128
    static let opacity = 0.05
    @MainActor static let tile: CGImage? = {
        var seed = GoopBackgroundSeed(state: GoopBackgroundSeed.phone)
        let noise = Data((0..<(side * side)).map { _ in UInt8(truncatingIfNeeded: seed.next()) })
        guard let pixels = CGDataProvider(data: noise as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side,
                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: pixels, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)
    }()
}
