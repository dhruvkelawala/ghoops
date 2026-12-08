import SwiftUI
import GHealthCore

extension LiveReadout {
    var heartColor: Color { showsUnit ? Goop.Color.zone5 : Goop.Color.text2 }
    var valueColor: Color { showsUnit ? Goop.Color.text1 : Goop.Color.text2 }
    var opacity: Double { dimmed ? Goop.Opacity.stale : 1 }
    var statusColor: Color {
        switch status {
        case .zone(let z): Goop.zones[z]
        case .reconnecting: Goop.Color.caution
        default: Goop.Color.text2
        }
    }
    var zoneColor: Color { zone.map { Goop.zones[$0] } ?? Goop.Color.text2 }
    var chipColor: Color {
        switch heart {
        case .live: Goop.Color.positive
        case .lost: Goop.Color.caution
        case .none, .ended: Goop.Color.text2
        }
    }
}

struct ActivityZoneMeter: View {
    var zone: Int?
    var marker = false
    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { z in
                RoundedRectangle(cornerRadius: Goop.Metric.radiusMark)
                    .fill(z <= (zone ?? 0) ? Goop.zones[z] : Goop.Color.plotGrid)
                    .frame(height: 8)
                    .shadow(color: z == zone ? Goop.zones[z].opacity(0.5) : .clear, radius: 6)
                    .overlay {
                        if marker, z == zone {
                            Circle().fill(.white).frame(width: 16, height: 16)
                                .overlay { Circle().strokeBorder(Goop.Color.liveActivityFill, lineWidth: 3) }
                        }
                    }
            }
        }.accessibilityLabel(zone.map { "Zone \($0)" } ?? "Zone unknown")
    }
}

struct GoopActivityTimer: View {
    var attributes: GoopActivityAttributes
    var state: GoopActivityAttributes.ContentState
    var body: some View {
        Group {
            if let elapsed = state.elapsed {
                Text(Self.time(elapsed))
            } else {
                let start = attributes.start.addingTimeInterval(state.pausedTotal)
                Text(timerInterval: start...max(start, attributes.start.addingTimeInterval(ActivitySession.recordingSpan)), countsDown: false)
            }
        }.monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
    }
    private static func time(_ seconds: Double) -> String {
        let n = max(0, Int(seconds))
        return n >= 3600 ? String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60) : String(format: "%d:%02d", n / 60, n % 60)
    }
}

struct GoopIslandLeading: View {
    var readout: LiveReadout
    var symbol: String
    var body: some View {
        HStack(spacing: 4) {
            if readout.heart == .ended {
                Image(systemName: symbol).foregroundStyle(Goop.Color.text1)
                Text(readout.statusText).goop(.labelMicro).foregroundStyle(Goop.Color.text2)
            } else {
                Image(systemName: "heart.fill").foregroundStyle(readout.heartColor)
                Text(readout.value).goop(.valueIsland).foregroundStyle(readout.valueColor)
            }
        }.opacity(readout.opacity)
            .accessibilityElement(children: .ignore).accessibilityLabel(readout.spoken)
            .accessibilityIdentifier("live-island-bpm")
            .privacySensitive()
    }
}
