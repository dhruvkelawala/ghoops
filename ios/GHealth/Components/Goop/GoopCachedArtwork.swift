import OSLog
import SwiftUI
import GHealthCore

struct GoopRenderedArtwork: Sendable {
    let image: CGImage
    let blurred: CGImage?
}

struct GoopArtworkRequest: Hashable, Sendable {
    enum Source: Hashable, Sendable {
        case ridge(NightRidgeNight?)
        case contour([Double?])
        case aurora
        case currents(hrv: Double?, dialY: CGFloat)
    }

    let source: Source
    let date: String
    let seed: UInt64
    let width: Int
    let height: Int
    let scale: CGFloat
    let fade: GoopArtworkFade
    let glass: Goop.CardGlass

    var pointSize: CGSize { CGSize(width: CGFloat(width) / scale, height: CGFloat(height) / scale) }

    var backdropID: String {
        "\(date)-\(seed)-\(width)x\(height)-\(glass.veilOpacity)-\(glass.rim != nil)-\(source.hashValue)"
    }

    init(source: Source, date: String, seed: UInt64, size: CGSize, scale: CGFloat,
         fade: GoopArtworkFade, glass: Goop.CardGlass) {
        self.source = source
        self.date = date
        self.seed = seed
        self.scale = scale
        self.fade = fade
        self.glass = glass
        width = Int((size.width * scale).rounded(.up))
        height = Int((size.height * scale).rounded(.up))
    }

    func render() -> GoopRenderedArtwork? {
        guard !Task.isCancelled, width > 0, height > 0, scale > 0,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let canvas = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        #if DEBUG
        let clock = ContinuousClock()
        let start = clock.now
        #endif
        canvas.translateBy(x: 0, y: CGFloat(height))
        canvas.scaleBy(x: scale, y: -scale)
        let size = pointSize
        switch source {
        case .ridge(let night): NightRidgeArt(night: night, date: date, seed: seed).draw(in: canvas, size: size)
        case .contour(let values): StrainReliefArt(values: values, seed: seed).draw(in: canvas, size: size)
        case .aurora: GoopAuroraArt(seed: seed).draw(in: canvas, size: size)
        case .currents(let hrv, let dialY): GoopCurrentsArt(hrv: hrv, dialY: dialY, seed: seed).draw(in: canvas, size: size)
        }
        guard !Task.isCancelled, let image = canvas.makeImage() else { return nil }
        #if DEBUG
        let elapsed = start.duration(to: clock.now).components
        let milliseconds = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
        Logger(subsystem: "io.ghealth.app", category: "HomeArtwork").info("Home artwork rendered \(width, privacy: .public)x\(height, privacy: .public) in \(milliseconds, privacy: .public) ms")
        #endif
        let blurred = GoopArtworkBlur.blur(image: image, size: size, scale: scale, fade: fade)
        guard !Task.isCancelled else { return nil }
        return GoopRenderedArtwork(image: image, blurred: blurred)
    }
}

struct GoopCachedArtwork: View {
    let request: GoopArtworkRequest
    let fade: Animation?
    var owner: GoopHomeStyle = .ridge
    var backdropState: GoopHomeBackdropState? = nil
    var echo: GoopEchoTarget? = nil

    @Environment(GoopSceneStore.self) private var sceneStore: GoopSceneStore?
    @State private var cache = Cache()
    @State private var displayed: Frame?

    var body: some View {
        ZStack {
            if let displayed {
                Image(decorative: displayed.artwork.image, scale: displayed.request.scale)
                    .resizable().id(displayed.request).transition(.opacity)
            }
        }
        .task(id: request) {
            guard let artwork = await cache.artwork(for: request), !Task.isCancelled,
                  displayed?.request != request else { return }
            withAnimation(fade) { displayed = Frame(request: request, artwork: artwork) }
            if let blurred = artwork.blurred {
                backdropState?.update(
                    GoopRenderedBackdrop(id: request.backdropID, blurred: blurred, glass: request.glass,
                                         base: request.fade.base, artSize: request.pointSize),
                    owner: owner
                )
                if let echo, let sceneStore { await sceneStore.publish(blurred: blurred, for: echo) }
            }
        }
        .onDisappear {
            cache.removeAll()
            displayed = nil
            backdropState?.clear(owner: owner)
        }
    }

    private struct Frame {
        let request: GoopArtworkRequest
        let artwork: GoopRenderedArtwork
    }

    @MainActor private final class Cache {
        private var frames: [String: Frame] = [:]
        private var pending: [GoopArtworkRequest: Job] = [:]
        private var selection: GoopArtworkRequest?

        private struct Job {
            let id = UUID()
            let task: Task<GoopRenderedArtwork?, Never>
        }

        func artwork(for request: GoopArtworkRequest) async -> GoopRenderedArtwork? {
            selection = request
            frames = frames.filter { retains($0.value.request) }
            for key in pending.keys where !retains(key) { pending.removeValue(forKey: key)?.task.cancel() }
            if let frame = frames[request.date], frame.request == request { return frame.artwork }
            let job = pending[request] ?? Job(task: Task.detached(priority: .utility) { request.render() })
            pending[request] = job
            let artwork = await job.task.value
            if pending[request]?.id == job.id {
                pending[request] = nil
                if let artwork, retains(request) { frames[request.date] = Frame(request: request, artwork: artwork) }
            }
            return artwork
        }

        func removeAll() {
            for job in pending.values { job.task.cancel() }
            pending.removeAll()
            frames.removeAll()
            selection = nil
        }

        private func retains(_ request: GoopArtworkRequest) -> Bool {
            guard let selection else { return false }
            if request.date == selection.date { return request == selection }
            return request.width == selection.width && request.height == selection.height && request.scale == selection.scale
                && (request.date == GoopFormat.addingDays(-1, to: selection.date)
                    || request.date == GoopFormat.addingDays(1, to: selection.date))
        }
    }
}
