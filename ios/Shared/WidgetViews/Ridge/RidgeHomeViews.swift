import SwiftUI
import WidgetKit
import GHealthCore

/// Which Home Screen layout a Ridge widget draws (widgets-redesign-spec §4).
enum RidgeHomeLayout: Equatable {
    case small(ScoreMetric), medium, large

    init(family: WidgetFamily, metric: ScoreMetric) {
        switch family {
        case .systemLarge: self = .large
        case .systemMedium: self = .medium
        default: self = .small(metric)
        }
    }

    var veil: RidgeWidgetBackground.Veil {
        switch self {
        case .small(.all): .smallAll
        case .small: .smallOne
        case .medium: .medium
        case .large: .large
        }
    }
}

/// A Ridge Home Screen widget's content. The art is the container background, drawn by `RidgeWidgetBackground`.
struct RidgeHomeView: View {
    let model: RidgeWidgetModel
    let layout: RidgeHomeLayout

    var body: some View {
        Group {
            if let message = model.message, model.state == .unpaired {
                VStack(spacing: 12) {
                    GoopMark().fill(.white.opacity(0.4)).frame(width: 28, height: 28)
                    Text(message).goop(.bodyMid).foregroundStyle(Goop.Color.text2).multilineTextAlignment(.center)
                }.padding(12).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                switch layout {
                case .small(.all): RidgeSmallAll(model: model)
                case .small(.hrv): RidgeSmallHRV(model: model)
                case .small(let metric): RidgeSmallOne(model: model, score: metric.ridgeScore)
                case .medium: RidgeMediumView(model: model)
                case .large: RidgeLargeView(model: model)
                }
            }
        }.foregroundStyle(Goop.Color.text1).dynamicTypeSize(.large)
            .redacted(reason: model.state == .placeholder ? .placeholder : [])
    }
}

extension ScoreMetric {
    var ridgeScore: RidgeWidgetModel.Score {
        switch self { case .sleep: .sleep; case .strain: .strain; default: .recovery }
    }
}

/// One score with its label beside it, dimmed while stale, read as one element (`Sleep, 93%`).
private struct RidgeScoreValue: View {
    let line: RidgeWidgetModel.ScoreLine
    let size: CGFloat
    let dimmed: Bool
    var spacing: CGFloat = 5

    var body: some View {
        RidgeLabelled(label: line.label, spacing: spacing) {
            ScoreText(value: line.value, percent: line.score.percent, size: size)
        }.opacity(dimmed ? Goop.Opacity.stale : 1)
            .accessibilityElement(children: .ignore).accessibilityLabel(line.spoken)
            .accessibilityIdentifier("ridge-score-\(line.score.rawValue)")
            .privacySensitive()
    }
}

/// The top-right corner of the small widgets: the stale badge, when stale.
private struct RidgeSmallCorner: View {
    let model: RidgeWidgetModel

    var body: some View {
        if case .stale(let text) = model.corner {
            RidgeStaleBadge(text: text).padding(.top, 13).padding(.trailing, 12)
        }
    }
}

private struct RidgeQualifier: View {
    let text: String?
    let dimmed: Bool

    var body: some View {
        if let text {
            Text(text).goop(.captionWidget).foregroundStyle(Goop.Color.text2).lineLimit(1)
                .opacity(dimmed ? Goop.Opacity.stale : 1).padding(.top, 4)
                .accessibilityHidden(true).privacySensitive()
        }
    }
}

/// Small, one value (spec §4.1).
struct RidgeSmallOne: View {
    let model: RidgeWidgetModel
    let score: RidgeWidgetModel.Score

    var body: some View {
        let line = model.line(score)
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            if model.state == .noData {
                Text("No data yet").goop(.bodyMid).foregroundStyle(Goop.Color.textSoft)
                Text(line.label).goop(.labelWidgetSmall).foregroundStyle(Goop.Color.textSoft).padding(.top, 2)
            } else {
                RidgeScoreValue(line: line, size: 42, dimmed: model.dimmed, spacing: 6)
            }
            RidgeMeter(fraction: line.fraction, color: line.color).padding(.top, 9)
            RidgeQualifier(text: line.qualifier, dimmed: model.dimmed)
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .overlay(alignment: .topTrailing) { RidgeSmallCorner(model: model) }
    }
}

/// Small, HRV: the value with `ms` and `HRV` beside it, and the range chip in place of a meter (spec §4.1).
struct RidgeSmallHRV: View {
    let model: RidgeWidgetModel
    private var hrv: RidgeWidgetModel.HRV { model.hrv }
    private var color: Color {
        guard let position = hrv.position else { return Goop.Color.textSoft }
        return position == .within ? Goop.Color.positive : hrv.attention ? Goop.Color.caution : Goop.Color.textSoft
    }
    private var chipFill: Color {
        hrv.position == .within ? Goop.Color.vitalChipFill : hrv.position != nil && hrv.attention ? Goop.Color.caution.opacity(0.12) : Goop.Color.neutral.opacity(0.15)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            RidgeLabelled(label: "HRV", spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(hrv.text).goop(.scoreWidgetHero).foregroundStyle(hrv.hasValue ? Goop.Color.text1 : Goop.Color.text2)
                    if hrv.hasValue { Text("ms").goop(.unitSmall).foregroundStyle(Goop.Color.text2) }
                }
            }.opacity(model.dimmed ? Goop.Opacity.stale : 1)
            HStack(spacing: 5) {
                if let position = hrv.position {
                    Image(systemName: position == .within ? "checkmark" : position == .above ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                        .font(.system(size: position == .within ? 9 : 7, weight: .semibold))
                }
                Text(hrv.chip).goop(hrv.position != nil ? .valueChip : .chip)
            }.fixedSize().foregroundStyle(color).padding(.vertical, 3).padding(.horizontal, 8)
                .background(chipFill, in: RoundedRectangle(cornerRadius: Goop.Metric.radiusChip))
                .opacity(model.dimmed ? Goop.Opacity.stale : 1).padding(.top, 8)
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .overlay(alignment: .topTrailing) { RidgeSmallCorner(model: model) }
            .accessibilityElement(children: .ignore).accessibilityLabel(hrv.spoken).privacySensitive()
    }
}

/// Small, all three (spec §4.2).
struct RidgeSmallAll: View {
    let model: RidgeWidgetModel

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Spacer(minLength: 0)
            ForEach(model.scores, id: \.score) { line in
                VStack(alignment: .leading, spacing: 4) {
                    RidgeScoreValue(line: line, size: 22, dimmed: model.dimmed)
                    RidgeMeter(fraction: line.fraction, color: line.color)
                }
            }
        }.padding(14).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
            .overlay(alignment: .topTrailing) { RidgeSmallCorner(model: model) }
    }
}

/// The medium and large header: last night's times with `LAST NIGHT` beside them, and the corner on the right.
private struct RidgeHeader: View {
    let model: RidgeWidgetModel
    var asleep = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                RidgeLabelled(label: "LAST NIGHT") {
                    Text(model.lastNight).goop(.valueSmall).foregroundStyle(model.lastNight == "—" ? Goop.Color.text2 : Goop.Color.text1)
                }.opacity(model.dimmed ? Goop.Opacity.stale : 1)
                    .accessibilityElement(children: .ignore).accessibilityLabel("Last night, \(model.lastNight)")
                if asleep, let text = model.asleep {
                    Text(text).goop(.captionWidget).foregroundStyle(Goop.Color.textSoft)
                }
            }.privacySensitive()
            Spacer(minLength: 8)
            switch model.corner {
            case .data(let text): Text(text).goop(.captionWidget).foregroundStyle(Goop.Color.textSoft).lineLimit(1)
            case .stale(let text): RidgeStaleBadge(text: text)
            case .noData: Text("No data yet").goop(.captionWidget).foregroundStyle(Goop.Color.textSoft)
            case .none: EmptyView()
            }
        }
    }
}

/// Three equal columns: Sleep, Recovery, Strain, each with its meter under it.
private struct RidgeScoreRow: View {
    let model: RidgeWidgetModel

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(model.scores, id: \.score) { line in
                VStack(alignment: .leading, spacing: 0) {
                    RidgeScoreValue(line: line, size: 28, dimmed: model.dimmed)
                    RidgeMeter(fraction: line.fraction, color: line.color).padding(.top, 6)
                    RidgeQualifier(text: line.qualifier, dimmed: model.dimmed)
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// Medium (spec §4.3).
struct RidgeMediumView: View {
    let model: RidgeWidgetModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RidgeHeader(model: model)
            Spacer(minLength: 0)
            RidgeScoreRow(model: model)
        }.padding(.horizontal, 16).padding(.vertical, 14)
    }
}

/// Large (spec §4.4).
struct RidgeLargeView: View {
    let model: RidgeWidgetModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            RidgeHeader(model: model, asleep: true)
            Spacer(minLength: 0)
            RidgeScoreRow(model: model)
            Rectangle().fill(.white.opacity(0.08)).frame(height: 1).padding(.top, 14)
            HStack(alignment: .bottom) {
                if !model.week.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("SLEEP · \(model.week.count) NIGHTS").goop(.labelMicro).foregroundStyle(Goop.Color.iconMuted)
                        RidgeWeekBars(bars: model.week).opacity(model.dimmed ? Goop.Opacity.stale : 1)
                    }.accessibilityElement(children: .ignore).accessibilityLabel("Sleep, last \(model.week.count) nights").privacySensitive()
                }
                Spacer(minLength: 8)
                VStack(alignment: .trailing, spacing: 10) {
                    RidgeLabelled(label: "BED BY") {
                        Text(model.bedBy).goop(.valueWidgetSide).foregroundStyle(model.bedBy == "—" ? Goop.Color.text2 : Goop.Color.text1)
                    }.accessibilityElement(children: .ignore).accessibilityLabel("Bed by, \(model.bedBy)").accessibilityIdentifier("ridge-bed-by")
                    RidgeLabelled(label: "HRV") {
                        HStack(alignment: .firstTextBaseline, spacing: 2) {
                            Text(model.hrv.text).goop(.valueWidgetSide).foregroundStyle(model.hrv.hasValue ? Goop.Color.text1 : Goop.Color.text2)
                            if model.hrv.hasValue { Text("ms").goop(.unitSmall).foregroundStyle(Goop.Color.text2) }
                        }
                    }.accessibilityElement(children: .ignore).accessibilityLabel(model.hrv.spoken).accessibilityIdentifier("ridge-hrv")
                }.opacity(model.dimmed ? Goop.Opacity.stale : 1).privacySensitive()
            }.padding(.top, 14)
        }.padding(16)
    }
}
