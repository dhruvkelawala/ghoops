import SwiftUI
import GHealthCore

/// Week in Review's answer line (week-review-spec.md §9.4, direction 3): a Sofia number with its words.
/// `compact` is the card's single line; the sheet puts the sub line under the number.
struct GoopWeekHeadline: View {
    var headline: WeekText.Headline
    var spoken: String
    var compact = false
    var body: some View {
        Group {
            if compact {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) { main; sub(dotted: true).lineLimit(1) }
                    VStack(alignment: .leading, spacing: 2) { main; sub(dotted: false) }
                }
            } else {
                VStack(alignment: .leading, spacing: 4) { main; sub(dotted: false) }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(compact ? "week-card-headline" : "week-headline")
    }
    private var main: some View {
        HStack(alignment: .firstTextBaseline, spacing: compact ? 6 : 8) {
            if let number = headline.number { Text(number).goop(compact ? .valueHours : .valueAverage) }
            Text(headline.words).goop(.unitLarge).fixedSize(horizontal: false, vertical: true)
        }
    }
    @ViewBuilder private func sub(dotted: Bool) -> some View {
        if let line = headline.sub {
            Text(dotted ? "· " + line : line).goop(.bodySmall).foregroundStyle(Goop.Color.textSoft).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// One Week in Review tile: label, rule, count against its target, a count bar and the status line, on the tile ground.
struct GoopWeekTile: View {
    var label: String
    var note: String?
    var value: String
    var unit: String
    var bar: GoopCountBar? = nil
    var status: String? = nil
    var met = false
    var detail: String? = nil
    var footer: String? = nil
    var spoken: String
    var identifier: String
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).goop(.labelTiny).foregroundStyle(Goop.Color.textSoft).lineLimit(1).minimumScaleFactor(0.8)
            Text(note ?? " ").goop(.rowNote).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).goop(.valueVital).foregroundStyle(value == "—" ? Goop.Color.text2 : Goop.Color.text1)
                Text(unit).goop(.rowNote).foregroundStyle(Goop.Color.text2)
            }.padding(.top, 8)
            if let bar { bar.padding(.top, 9) }
            if let status { statusLine(status).padding(.top, 7) }
            if let footer { Text(footer).goop(.rowNote).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true).padding(.top, 9) }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.top, 13).padding(.horizontal, 14).padding(.bottom, 12)
            .background { GoopCardGround(kind: .tile, radius: Goop.Metric.radiusTile) }
            .accessibilityElement(children: .ignore).accessibilityLabel(spoken).accessibilityIdentifier(identifier)
    }
    private func statusLine(_ word: String) -> some View {
        let head = HStack(spacing: 4) {
            Text(word).goop(.labelMicro).foregroundStyle(met ? Goop.Color.positive : Goop.Color.text2)
            if met { GoopSymbol(name: "checkmark", size: 10, color: Goop.Color.positive, weight: .bold) }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) { head; if let detail { Text(detail).goop(.rowNote).foregroundStyle(Goop.Color.text2).lineLimit(1) } }
            VStack(alignment: .leading, spacing: 1) { head; if let detail { Text(String(detail.drop { $0 == "·" || $0 == " " })).goop(.rowNote).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true) } }
        }.frame(minHeight: 15, alignment: .leading)
    }
}

extension GoopWeekTile {
    /// A target's tile, all words from `WeekText`.
    init(_ target: WeekText.Target, week: Week) {
        let progress = WeekText.progress(target, in: week), status = WeekText.status(target, in: week)
        self.init(label: WeekText.tileLabel(target), note: WeekText.tileNote(target, in: week), value: progress.value, unit: progress.unit,
                  bar: GoopCountBar(fill: WeekText.fill(target, in: week), color: target.color), status: WeekText.statusWord(status), met: status == "met",
                  detail: WeekText.statusDetail(target, in: week), spoken: WeekText.tileSpoken(target, in: week), identifier: "week-tile-\(target.rawValue)")
    }
}

extension GoopStatCells.Cell {
    /// A target's cell on the Week in Review card.
    init(_ target: WeekText.Target, week: Week) {
        let progress = WeekText.progress(target, in: week)
        self.init(label: WeekText.cellLabel(target), spoken: WeekText.tileLabel(target).capitalized, value: progress.value, unit: progress.unit,
                  met: WeekText.status(target, in: week) == "met", bar: GoopCountBar(fill: WeekText.fill(target, in: week), color: target.color, height: 4))
    }
}

extension WeekText.Target {
    /// The pillar hue a target's bar fills in (spec §9.2).
    var color: SwiftUI.Color {
        switch self {
        case .sleep: Goop.Color.sleep
        case .activity: Goop.Color.strain
        case .strength: Goop.Color.strainLight
        }
    }
}
