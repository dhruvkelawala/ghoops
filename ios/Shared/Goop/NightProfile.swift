import SwiftUI
import GHealthCore

/// Last night's skyline as a silhouette: the stage heights Night ridge uses, Gaussian-smoothed (widgets-redesign-spec §5.2).
/// The 140 samples and σ 2.5 are drawing choices. Without a night it is a flat line along the bottom.
struct NightProfile: Shape {
    let night: NightRidgeNight?
    var closed = true

    static let samples = 140
    static let sigma: CGFloat = 2.5

    func path(in rect: CGRect) -> Path {
        let heights = Self.heights(night)
        var path = Path()
        for (index, height) in heights.enumerated() {
            let point = CGPoint(x: rect.minX + rect.width * CGFloat(index) / CGFloat(max(1, heights.count - 1)),
                                y: rect.maxY - rect.height * height)
            if index == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        if closed {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.closeSubpath()
        }
        return path
    }

    /// 0…1 per sample; all zero without a night.
    static func heights(_ night: NightRidgeNight?) -> [CGFloat] {
        guard let night, night.duration > 0 else { return Array(repeating: 0, count: samples) }
        let raw = (0..<samples).map { index -> CGFloat in
            let time = Double(index) / Double(samples - 1) * night.duration
            return night.stages.first { $0.start <= time && time < $0.end }?.height ?? 0
        }
        let radius = Int((sigma * 3).rounded(.up))
        let weights = (-radius...radius).map { exp(-CGFloat($0 * $0) / (2 * sigma * sigma)) }
        return raw.indices.map { focus in
            var value: CGFloat = 0
            var total: CGFloat = 0
            for index in max(0, focus - radius)...min(raw.count - 1, focus + radius) {
                value += raw[index] * weights[index - focus + radius]
                total += weights[index - focus + radius]
            }
            return value / total
        }
    }
}

/// The skyline filled in an opaque grey with a white line on top, as the Lock Screen asks (no white at an opacity).
struct NightProfileView: View {
    let night: NightRidgeNight?
    var fill: Color = Color(white: 0.45)
    var line: CGFloat = 1.3

    var body: some View {
        ZStack {
            if night != nil { NightProfile(night: night).fill(fill) }
            NightProfile(night: night, closed: false).stroke(.white, style: StrokeStyle(lineWidth: line, lineCap: .round, lineJoin: .round))
        }.accessibilityHidden(true)
    }
}
