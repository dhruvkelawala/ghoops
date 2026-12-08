import SwiftUI
import WidgetKit
import GHealthCore

/// The Label-Beside Rule: the value first, then its label in small capitals on the value's baseline (`93% SLEEP`).
struct RidgeLabelled<Value: View>: View {
    let label: String
    var style: Goop.TextStyle = .labelWidgetSmall
    var spacing: CGFloat = 5
    @ViewBuilder let value: () -> Value

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: spacing) {
            value()
            Text(label).goop(style).foregroundStyle(Goop.Color.textSoft).lineLimit(1).fixedSize()
        }
    }
}

/// A 3-pt meter on the score's schema range. With no value it draws the track alone.
struct RidgeMeter: View {
    let fraction: Double?
    let color: Color
    var track: Color = .white.opacity(0.16)
    var height: CGFloat = 3

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Goop.Metric.radiusMark).fill(track)
                if let fraction {
                    RoundedRectangle(cornerRadius: Goop.Metric.radiusMark).fill(color)
                        .frame(width: proxy.size.width * min(max(fraction, 0), 1))
                        .widgetAccentable()
                }
            }
        }.frame(height: height).accessibilityHidden(true)
    }
}

/// The amber clock and the stale text: the data's age (`7h`) or the scores' day (`Tue 10`).
struct RidgeStaleBadge: View {
    let text: String

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "clock").foregroundStyle(Goop.Color.caution)
            Text(text).foregroundStyle(Goop.Color.text2)
        }.goop(.captionWidget).fixedSize()
    }
}

/// Seven nights of Sleep, oldest first; a missing night leaves a gap.
struct RidgeWeekBars: View {
    let bars: [RidgeWidgetModel.WeekBar]
    static let barWidth: CGFloat = 11
    static let gap: CGFloat = 5
    static let height: CGFloat = 30

    var body: some View {
        HStack(alignment: .bottom, spacing: Self.gap) {
            ForEach(bars, id: \.date) { bar in
                VStack(spacing: 4) {
                    ZStack(alignment: .bottom) {
                        Color.clear
                        if let fraction = bar.fraction {
                            RoundedRectangle(cornerRadius: Goop.Metric.radiusMark).fill(Goop.Color.sleep)
                                .frame(height: max(2, Self.height * fraction)).widgetAccentable()
                        }
                    }.frame(width: Self.barWidth, height: Self.height)
                    Text(bar.initial).goop(.captionWidget).foregroundStyle(bar.isToday ? Goop.Color.text1 : Goop.Color.text2)
                }
            }
        }.accessibilityHidden(true)
    }
}

extension RidgeWidgetModel.Score {
    var goop: GoopScore {
        switch self { case .sleep: .sleep; case .recovery: .recovery; case .strain: .strain }
    }
}

extension RidgeWidgetModel.ScoreLine {
    var color: Color { score.goop.color(band: band) }
}

/// The widget's removable background: the slice under a `ridgeLayer4` veil (widgets-redesign-spec §3.3).
struct RidgeWidgetBackground: View {
    enum Veil {
        case smallOne, smallAll, medium, large

        var stops: [Gradient.Stop] {
            let layer = Goop.Color.ridgeLayer4
            switch self {
            case .smallOne: return [.init(color: layer.opacity(0), location: 0.40), .init(color: layer.opacity(0.82), location: 1)]
            case .smallAll: return [.init(color: layer.opacity(0), location: 0), .init(color: layer.opacity(0.86), location: 1)]
            case .medium: return [.init(color: layer.opacity(0), location: 0.35), .init(color: layer.opacity(0.85), location: 1)]
            case .large: return [.init(color: layer.opacity(0), location: 0.30), .init(color: layer.opacity(0.72), location: 0.56),
                                 .init(color: layer.opacity(0.90), location: 0.80), .init(color: layer.opacity(0.90), location: 1)]
            }
        }
    }

    let art: RidgeArt?
    let veil: Veil
    /// Home's sheen and rim, fresh only.
    var glass = false

    var body: some View {
        ZStack {
            Goop.Color.ridgeSky0
            if let art { Image(decorative: art.image, scale: 1).resizable().scaledToFill() }
            LinearGradient(stops: veil.stops, startPoint: .top, endPoint: .bottom)
            if glass { RidgeGlass() }
        }
    }
}

/// Home's 5 % top sheen and the 1-pt `ridgeRim` light, inside the widget's own corner. Fresh only.
struct RidgeGlass: View {
    static let sheenOpacity = 0.05
    static let sheenStop: CGFloat = 0.55
    static let rimStops: [(location: CGFloat, opacity: Double)] = [(0, 0.34), (0.30, 0.10), (1, 0.04)]

    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: Goop.Color.text1.opacity(Self.sheenOpacity), location: 0),
                                   .init(color: Goop.Color.text1.opacity(0), location: Self.sheenStop)],
                           startPoint: .top, endPoint: .bottom)
            ContainerRelativeShape().inset(by: 0.5)
                .stroke(LinearGradient(stops: Self.rimStops.map { .init(color: Goop.Color.ridgeRim.opacity($0.opacity), location: $0.location) },
                                       startPoint: .top, endPoint: .bottom), lineWidth: 1)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
