import SwiftUI
import GHealthCore

struct JournalCard: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let journal: Journal
    @Binding var day: JournalText.HomeDay
    let status: (String) -> GoopActivity.Status?
    let tap: (String, String) -> Void

    var body: some View {
        let date = day.date(defaultDate: journal.defaultDate)
        GoopCard {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(spacing: 10))
            layout {
                VStack(alignment: .leading, spacing: 3) {
                    Text("JOURNAL").goop(.labelCard).accessibilityAddTraits(.isHeader)
                    JournalSaveLabel(status: status(date))
                }.frame(maxWidth: .infinity, alignment: .leading)
                selector
            }
            JournalHabits(journal: journal, date: date) { tap(date, $0) }.padding(.top, 14)
            GoopFootnote(text: JournalText.homeFootnote(date: date)).padding(.top, 12)
        }.accessibilityElement(children: .contain).accessibilityIdentifier("journal-card")
    }

    private var selector: some View {
        let selection = Binding(get: { day.rawValue }, set: { value in
            if let next = JournalText.HomeDay(rawValue: value) { day = next }
        })
        return GoopRangeSelector(options: JournalText.HomeDay.allCases.map(\.rawValue), selection: selection, identifier: {
            "journal-day-\($0.lowercased().replacingOccurrences(of: " ", with: "-"))"
        }, fitsLabels: true)
    }
}

struct JournalHabits: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let journal: Journal
    let date: String
    var editable = true
    let tap: (String) -> Void

    var body: some View {
        let answers = journal.entry(on: date)?.answers ?? [:]
        let columns = typeSize.isAccessibilitySize ? 1 : 3
        let behaviours = journal.behaviours
        VStack(spacing: 8) {
            ForEach(Array(stride(from: 0, to: behaviours.count, by: columns)), id: \.self) { first in
                HStack(spacing: 8) {
                    ForEach(first..<(first + columns), id: \.self) { index in
                        if index < behaviours.count {
                            let behaviour = behaviours[index]
                            JournalHabitButton(behaviour: behaviour, date: date, isOn: answers[behaviour.key] == true) {
                                tap(behaviour.key)
                            }
                        } else {
                            Color.clear.accessibilityHidden(true)
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .disabled(!editable)
        .opacity(editable ? 1 : Goop.Opacity.disabled)
    }
}

struct JournalHabitButton: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    let behaviour: JournalBehaviour
    let date: String
    let isOn: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: toggle) {
            let accessible = typeSize.isAccessibilitySize
            let layout = accessible ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 6))
            let shape = RoundedRectangle(cornerRadius: Goop.Metric.radiusButton)
            let ink = isOn ? Goop.Color.text1 : Goop.Color.textSoft
            layout {
                GoopSymbol(name: symbol, size: 22, color: ink, weight: .medium)
                Text(behaviour.name.uppercased()).goop(.labelSmall)
                    .multilineTextAlignment(accessible ? .leading : .center).lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, accessible ? 14 : 4).padding(.vertical, 4)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 70, maxHeight: .infinity, alignment: accessible ? .leading : .center)
            .background(isOn ? Goop.Color.strain.opacity(0.15) : .clear, in: shape)
            .overlay { shape.strokeBorder(isOn ? Goop.Color.strain : Goop.Color.outlineBorder, lineWidth: 1.5) }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle("\(behaviour.name), \(JournalText.dateLabel(date))", isOn: Binding(get: { isOn }, set: { _ in toggle() }))
                .accessibilityHint(behaviour.question)
                .accessibilityIdentifier("journal-habit-\(behaviour.key)")
        }
    }

    private func toggle() {
        UISelectionFeedbackGenerator().selectionChanged()
        tap()
    }

    private var symbol: String {
        switch behaviour.key {
        case "alcohol": "wineglass"
        case "late_caffeine": "cup.and.saucer"
        case "late_meal": "fork.knife"
        case "screen_in_bed": "iphone"
        case "stress": "bolt.heart"
        case "sick": "thermometer.medium"
        case "travel": "airplane"
        case "sauna": "flame"
        case "cold_exposure": "snowflake"
        case "melatonin": "pills"
        default: "circle"
        }
    }
}

struct JournalSaveLabel: View {
    let status: GoopActivity.Status?

    var body: some View {
        if let status {
            Text(status == .waiting ? "PENDING" : "SAVING").goop(.labelMicro)
                .foregroundStyle(status == .waiting ? Goop.Color.caution : Goop.Color.text2)
                .accessibilityIdentifier("journal-pending")
        }
    }
}
