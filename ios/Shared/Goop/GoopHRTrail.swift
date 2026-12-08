import SwiftUI
import GHealthCore

/// The last 16 minutes of heart rate as a ridge, each moment in its zone's colour (widgets-redesign-spec §6.4).
/// It scales to its own lowest and highest reading, a drawing rule rather than an engine number.
struct GoopHRTrail: View {
    let trail: [Int?]
    let zones: [Int?]?
    let readout: LiveReadout
    var dot = true
    var fill = true
    var lineWidth: CGFloat = 1.8

    private static let low: CGFloat = 0.85
    private static let high: CGFloat = 0.12

    var body: some View {
        Canvas { context, size in
            let inset: CGFloat = dot ? 7 : 0
            let points = Self.points(trail, in: CGSize(width: max(0, size.width - inset), height: size.height))
            guard points.contains(where: { $0 != nil }) else {
                var flat = Path()
                flat.move(to: CGPoint(x: 0, y: size.height - 0.5))
                flat.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
                context.stroke(flat, with: .color(Goop.Color.text2.opacity(0.5)), lineWidth: 1)
                return
            }
            let runs = Self.runs(points)
            if fill {
                let shade = readout.zone.map { Goop.zones[$0] }
                let stops: [Gradient.Stop] = shade.map { [.init(color: $0.opacity(0.42), location: 0), .init(color: $0.opacity(0), location: 1)] }
                    ?? [.init(color: Goop.Color.text2.opacity(0.16), location: 0), .init(color: Goop.Color.text2.opacity(0.16), location: 1)]
                for run in runs where run.count > 1 {
                    var area = Path()
                    area.move(to: CGPoint(x: run[0].x, y: size.height))
                    run.forEach { area.addLine(to: $0) }
                    area.addLine(to: CGPoint(x: run[run.count - 1].x, y: size.height))
                    area.closeSubpath()
                    context.fill(area, with: .linearGradient(Gradient(stops: stops), startPoint: CGPoint(x: 0, y: size.height * Self.high),
                                                             endPoint: CGPoint(x: 0, y: size.height)))
                }
            }
            let line = Gradient(stops: Self.colourStops(zones, count: trail.count))
            for run in runs {
                var path = Path()
                path.move(to: run[0])
                if run.count == 1 { path.addLine(to: CGPoint(x: run[0].x + 0.1, y: run[0].y)) }
                run.dropFirst().forEach { path.addLine(to: $0) }
                context.stroke(path, with: .linearGradient(line, startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0)),
                               style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            }
            if dot, let last = points.last(where: { $0 != nil }) ?? nil {
                let ring = CGRect(x: last.x - 7, y: last.y - 7, width: 14, height: 14)
                context.fill(Path(ellipseIn: ring), with: .color(readout.zoneColor))
                context.fill(Path(ellipseIn: ring.insetBy(dx: 2.5, dy: 2.5)), with: .color(.white))
            }
        }.opacity(readout.opacity).accessibilityHidden(true)
    }

    /// x spreads the bins evenly (short of the dot's ring at the right edge); y maps the lowest present bin to 85 % of the height and the highest to 12 %.
    static func points(_ trail: [Int?], in size: CGSize) -> [CGPoint?] {
        let present = trail.compactMap { $0 }
        guard let lowest = present.min(), let highest = present.max() else { return trail.map { _ in nil } }
        let step = trail.count > 1 ? size.width / CGFloat(trail.count - 1) : 0
        return trail.enumerated().map { index, bpm in
            guard let bpm else { return nil }
            let level = highest == lowest ? 0.5 : CGFloat(bpm - lowest) / CGFloat(highest - lowest)
            let fraction = highest == lowest ? 0.5 : low + (high - low) * level
            return CGPoint(x: CGFloat(index) * step, y: size.height * fraction)
        }
    }

    /// A nil bin breaks the line, leaving a gap (The Missing-Is-Grey Rule).
    static func runs(_ points: [CGPoint?]) -> [[CGPoint]] {
        var runs: [[CGPoint]] = [[]]
        for point in points {
            if let point { runs[runs.count - 1].append(point) } else if !runs[runs.count - 1].isEmpty { runs.append([]) }
        }
        return runs.filter { !$0.isEmpty }
    }

    static func colourStops(_ zones: [Int?]?, count: Int) -> [Gradient.Stop] {
        guard count > 1 else { return [.init(color: Goop.Color.text2, location: 0)] }
        return (0..<count).map { index in
            let zone = zones.flatMap { index < $0.count ? $0[index] : nil }
            let color = zone.map { Goop.zones[min(max($0, 0), Goop.zones.count - 1)] } ?? Goop.Color.text2
            return .init(color: color, location: CGFloat(index) / CGFloat(count - 1))
        }
    }
}
