import CoreGraphics
import Foundation

/// Last night's stages as heights for Night ridge, or nil when the night has no stages to draw.
public struct NightRidgeNight: Hashable, Sendable {
    public let duration: TimeInterval
    public let stages: [Stage]

    public struct Stage: Hashable, Sendable {
        public let start: TimeInterval
        public let end: TimeInterval
        public let height: CGFloat

        public init(start: TimeInterval, end: TimeInterval, height: CGFloat) {
            self.start = start
            self.end = end
            self.height = height
        }
    }

    public init(duration: TimeInterval, stages: [Stage]) {
        self.duration = duration
        self.stages = stages
    }

    public init?(sleep: Sleep) {
        guard let session = sleep.session, session.mainSleep, session.type?.uppercased() != "CLASSIC",
              let chart = sleep.hypnogram, chart.end > chart.start else { return nil }
        let stages = chart.segments.compactMap { segment -> Stage? in
            let height: CGFloat
            switch segment.stage {
            case "awake": height = 0
            case "rem": height = 0.42
            case "light": height = 0.6
            case "deep": height = 1
            default: return nil
            }
            guard segment.end > segment.start else { return nil }
            return Stage(start: segment.start.timeIntervalSince(chart.start),
                         end: segment.end.timeIntervalSince(chart.start), height: height)
        }
        guard stages.contains(where: { $0.height > 0 }) else { return nil }
        duration = chart.end.timeIntervalSince(chart.start)
        self.stages = stages
    }
}

