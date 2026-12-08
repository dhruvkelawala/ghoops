import SwiftUI
import WidgetKit
import GHealthCore

/// The Ridge Lock Screen widgets (widgets-redesign-spec §5). iOS tints them, so every mark is white or an opaque grey.
struct RidgeLockView: View {
    let model: RidgeWidgetModel
    let family: WidgetFamily
    var metric: ScoreMetric = .recovery
    var line: LockExtraLine = .none

    var body: some View {
        Group {
            if let message = model.message {
                Text(message).goop(.bodyMid).multilineTextAlignment(.center).minimumScaleFactor(0.65)
            } else {
                switch family {
                case .accessoryCircular: RidgeLockCircular(model: model, metric: metric)
                case .accessoryRectangular: RidgeLockRectangular(model: model, line: line)
                default: RidgeLockInline(model: model)
                }
            }
        }.foregroundStyle(.white).widgetAccentable().dynamicTypeSize(.large)
            .redacted(reason: model.state == .placeholder ? .placeholder : [])
    }
}

private struct RidgeLockClock: View {
    var body: some View { Image(systemName: "clock").font(.system(size: 10)) }
}

/// Inline, beside the date (spec §5.1). A sentence, so the Label-Beside Rule doesn't apply.
struct RidgeLockInline: View {
    let model: RidgeWidgetModel

    var body: some View {
        HStack(spacing: 4) {
            if model.state == .staleAfterWake, case .stale(let day) = model.corner {
                RidgeLockClock()
                Text("Scores from \(day)")
            } else {
                if model.dimmed { RidgeLockClock() }
                else if model.bedBy != "—" { Image(systemName: "moon.fill") }
                Group {
                    if model.bedBy != "—" { Text("Bed by \(model.bedBy)") }
                    else {
                        Text("Sleep \(model.line(.sleep).text) · Rec \(model.line(.recovery).text) · Strain \(model.line(.strain).text)")
                            .accessibilityLabel(model.inlineSpoken)
                    }
                }.monospacedDigit().opacity(model.dimmed ? Goop.Opacity.stale : 1)
            }
        }.font(.caption).privacySensitive()
    }
}

/// Rectangular (spec §5.2): Sleep, last night's skyline, then bedtime, the extra line and wake.
struct RidgeLockRectangular: View {
    let model: RidgeWidgetModel
    let line: LockExtraLine

    private var centre: String {
        switch line {
        case .none: model.asleep ?? ""
        case .hrv: model.hrv.hasValue ? "HRV \(model.hrv.text) ms" : "HRV —"
        case .bedtime: "Bed by \(model.bedBy)"
        }
    }

    var body: some View {
        let sleep = model.line(.sleep)
        VStack(alignment: .leading, spacing: 3) {
            RidgeLabelled(label: sleep.label, style: .labelLockRow, spacing: 4) {
                Text(sleep.text).goop(.valueLock)
            }.opacity(model.dimmed ? Goop.Opacity.stale : 1)
                .accessibilityElement(children: .ignore).accessibilityLabel(sleep.spoken).accessibilityIdentifier("ridge-lock-sleep")
            ZStack {
                NightProfileView(night: model.stages)
                if model.stages == nil { Text("No data yet").goop(.captionWidget) }
            }.frame(height: 30).frame(maxWidth: .infinity).opacity(model.dimmed ? Goop.Opacity.stale : 1)
            HStack(spacing: 4) {
                Text(model.bedtime).goop(.valueLockTime)
                Spacer(minLength: 2)
                if case .stale(let text) = model.corner {
                    HStack(spacing: 3) { RidgeLockClock(); Text(text).goop(.captionWidget) }
                } else {
                    Text(centre).goop(.captionWidget).lineLimit(1)
                }
                Spacer(minLength: 2)
                Text(model.wake).goop(.valueLockTime)
            }.accessibilityElement(children: .combine)
        }.privacySensitive()
    }
}

/// Circular (spec §5.3). After a possible wake the value is `—`: the circle has no room for a day.
struct RidgeLockCircular: View {
    let model: RidgeWidgetModel
    let metric: ScoreMetric

    private var value: String {
        if model.state == .staleAfterWake { return "—" }
        return metric.isHRV ? model.hrv.text : model.line(metric.ridgeScore).number
    }
    private var label: String { metric.isHRV ? "HRV" : metric.ridgeScore.shortLabel }
    private var spoken: String {
        if metric.isHRV { return "HRV, \(value) milliseconds\(model.spokenSuffix)" }
        if model.state == .staleAfterWake { return "\(metric.ridgeScore.title), \(value)\(model.spokenSuffix)" }
        return model.line(metric.ridgeScore).spoken
    }

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                if !metric.isHRV && metric.ridgeScore == .strain {
                    Text(value).goop(.valueLockHero)
                    meter.padding(.top, 3)
                    Text(label).goop(.labelLock).padding(.top, 3)
                } else {
                    RidgeLabelled(label: label, style: .labelLock, spacing: 2) { Text(value).goop(.valueLockHero) }
                    if !metric.isHRV && metric.ridgeScore == .sleep {
                        ZStack {
                            NightProfileView(night: model.stages, fill: Color(white: 0.55), line: 1)
                        }.frame(width: 40, height: 11).padding(.top, 3)
                    } else if !metric.isHRV {
                        meter.padding(.top, 5)
                    }
                }
            }.opacity(model.dimmed ? Goop.Opacity.stale : 1)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottomTrailing) { if model.dimmed { RidgeLockClock() } }
            .accessibilityElement(children: .ignore).accessibilityLabel(spoken).privacySensitive()
    }

    private var meter: some View {
        RidgeMeter(fraction: model.state == .staleAfterWake ? nil : model.line(metric.ridgeScore).fraction,
                   color: .white, track: Color(white: 0.28)).frame(width: 34)
    }
}
