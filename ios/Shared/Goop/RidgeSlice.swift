import CoreGraphics
import OSLog
import SwiftUI
import WidgetKit
import GHealthCore

/// One slice of Night ridge's 402 × 874-pt canvas, drawn straight into a bitmap at a widget's pixel size
/// (widgets-redesign-spec §3.2). The full canvas is never drawn.
enum RidgeSlice {
    static let canvas = CGSize(width: 402, height: 874)
    /// Slices render at 2x, not the screen's 3x: the art is soft gradients, and 2x keeps the extension's memory down
    /// (lead answer to the R1–R7 builder, 2026-12-02).
    static let scale: CGFloat = 2

    /// The slice's origin and width on the canvas; its height follows the widget's aspect.
    struct Window: Equatable, Sendable {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat

        static let small = Self(x: 170, y: 40, width: 232)
        static let medium = Self(x: 0, y: 28, width: 402)
        static let large = Self(x: 0, y: 0, width: 402)
    }

    /// The slice a Home Screen family draws, or nil for the Lock Screen families, which draw no art.
    static func window(for family: WidgetFamily) -> Window? {
        switch family {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        case .systemLarge: return .large
        default: return nil
        }
    }

    static func render(night: NightRidgeNight?, date: String, seed: UInt64, slice: Window, size: CGSize, scale: CGFloat) -> CGImage? {
        let width = Int((size.width * scale).rounded(.up))
        let height = Int((size.height * scale).rounded(.up))
        guard width > 0, height > 0, slice.width > 0,
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let canvas = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                     space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let clock = ContinuousClock()
        let start = clock.now
        let zoom = size.width / slice.width * scale
        canvas.translateBy(x: 0, y: CGFloat(height))
        canvas.scaleBy(x: zoom, y: -zoom)
        canvas.translateBy(x: -slice.x, y: -slice.y)
        NightRidgeArt(night: night, date: date, seed: seed).draw(in: canvas, size: Self.canvas)
        let image = canvas.makeImage()
        let elapsed = start.duration(to: clock.now).components
        let milliseconds = Double(elapsed.seconds) * 1_000 + Double(elapsed.attoseconds) / 1e15
        Logger(subsystem: "io.ghealth.app", category: "HomeArtwork")
            .info("Ridge widget slice rendered \(width, privacy: .public)x\(height, privacy: .public) in \(milliseconds, privacy: .public) ms")
        return image
    }
}

/// A rendered slice, passed from the timeline provider to the views. Views never draw art.
struct RidgeArt: @unchecked Sendable {
    let image: CGImage
}
