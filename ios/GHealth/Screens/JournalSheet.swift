import SwiftUI
import GHealthCore

enum JournalSymbol {
    static func name(for key: String) -> String {
        switch key {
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
        case "cannabis": "leaf"
        default: "circle"
        }
    }
}

struct JournalSheet: View {
    @Environment(AppModel.self) private var model
    @State private var date: String

    init(initialDate: String) {
        _date = State(initialValue: initialDate)
    }

    static func oldestEditableDate(journal: Journal, limits: EditLimits?) -> String {
        guard let limits else { return journal.from }
        return max(journal.from, GoopFormat.addingDays(-limits.horizonDays, to: journal.defaultDate))
    }

    var body: some View {
        GoopSheet(title: "JOURNAL") {
            if let journal = model.journal {
                JournalSheetContent(journal: journal, date: $date)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journal-sheet")
    }
}

private struct JournalSheetContent: View {
    @Environment(AppModel.self) private var model
    let journal: Journal
    @Binding var date: String

    var body: some View {
        let oldest = JournalSheet.oldestEditableDate(journal: journal, limits: model.editLimits)
        let editable = EditLimits.editable(cycleDate: GoopFormat.addingDays(1, to: date),
                                           defaultDate: journal.defaultDate, limits: model.editLimits)
        let answers = journal.entry(on: date)?.answers ?? [:]
        let tapped = journal.behaviours.count { answers[$0.key] == true }
        let status = model.journalStatus(on: date)

        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 2) {
                GoopDateControl(date: date, defaultDate: journal.defaultDate, oldestDate: oldest) { date = $0 }
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(JournalText.tapStatus(tapped)).goop(.bodySmall).foregroundStyle(Goop.Color.text2)
                        .accessibilityIdentifier("journal-status")
                    if let status {
                        Text(" · ").goop(.bodySmall).foregroundStyle(Goop.Color.text2).accessibilityHidden(true)
                        JournalSaveLabel(status: status)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 2)

            JournalMoonsGrid(journal: journal, date: date, editable: editable) { key in
                model.tapJournal(date, key: key)
            }
            .padding(.top, 16)

            if let impact = journal.impact {
                JournalImpactCard(
                    impact: impact,
                    behaviours: journal.behaviours,
                    startedOn: journal.startedOn,
                    constants: model.cached?.snapshot.scoreConstants?.journal,
                    updating: model.journalImpactUpdating,
                    host: model.hostName
                )
                .padding(.top, 24)
            }
        }
    }
}

struct JournalMoonsGrid: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var width: CGFloat = GoopScreen.size.width - 32
    let journal: Journal
    let date: String
    var editable = true
    let tap: (String) -> Void

    var body: some View {
        let answers = journal.entry(on: date)?.answers ?? [:]
        Group {
            if typeSize.isAccessibilitySize {
                VStack(spacing: 12) {
                    ForEach(journal.behaviours) { behaviour in
                        JournalMoonButton(behaviour: behaviour, date: date, isOn: answers[behaviour.key] == true, accessible: true) {
                            tap(behaviour.key)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                let rows = stride(from: 0, to: journal.behaviours.count, by: 5).map {
                    Array(journal.behaviours[$0..<min($0 + 5, journal.behaviours.count)])
                }
                let columnWidth = max(52, (width - 32) / 5)
                VStack(spacing: 16) {
                    ForEach(rows.indices, id: \.self) { rowIndex in
                        HStack(alignment: .top, spacing: 8) {
                            ForEach(rows[rowIndex]) { behaviour in
                                JournalMoonButton(behaviour: behaviour, date: date, isOn: answers[behaviour.key] == true, accessible: false) {
                                    tap(behaviour.key)
                                }
                                .frame(width: columnWidth, alignment: .top)
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measured in
                    if measured > 0 { width = measured }
                }
            }
        }
        .disabled(!editable)
        .opacity(editable ? 1 : Goop.Opacity.disabled)
    }
}

struct JournalMoonButton: View {
    @Environment(\.goopAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let behaviour: JournalBehaviour
    let date: String
    let isOn: Bool
    let accessible: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: toggle) { EmptyView() }
            .buttonStyle(JournalMoonButtonStyle { pressed in
                if accessible {
                    HStack(spacing: 12) {
                        disc(size: 36, symbolSize: 16, pressed: pressed)
                        Text(behaviour.name.uppercased()).goop(.labelMicro)
                            .foregroundStyle(isOn ? Goop.Color.text1 : Goop.Color.textSoft)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                } else {
                    VStack(spacing: 7) {
                        disc(size: 52, symbolSize: 20, pressed: pressed)
                        // Every label sits in the same two-line labelMicro slot so discs share one centre line across a row.
                        ZStack(alignment: .top) {
                            Text("X\nX").goop(.labelMicro).hidden().accessibilityHidden(true)
                            Text(behaviour.name.uppercased()).goop(.labelMicro)
                                .foregroundStyle(isOn ? Goop.Color.text1 : Goop.Color.textSoft)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.85)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .top)
                    .contentShape(Rectangle())
                }
            })
            .accessibilityRepresentation {
                Toggle("\(behaviour.name), \(JournalText.dateLabel(date))", isOn: Binding(get: { isOn }, set: { _ in toggle() }))
                    .accessibilityHint(behaviour.question)
                    .accessibilityAddTraits(isOn ? .isSelected : [])
                    .accessibilityIdentifier("journal-habit-\(behaviour.key)")
            }
    }

    private func disc(size: CGFloat, symbolSize: CGFloat, pressed: Bool) -> some View {
        ZStack {
            Circle().fill(Goop.Color.dialWell.opacity(0.6))
            Circle().strokeBorder(Goop.Color.gridOnArt, lineWidth: 1)
            Circle().fill(accent).opacity(isOn ? 1 : 0)
            GoopSymbol(name: JournalSymbol.name(for: behaviour.key), size: symbolSize,
                       color: isOn ? Goop.Color.sheetFill : Goop.Color.textSoft,
                       weight: isOn ? .medium : .light)
        }
        .frame(width: size, height: size)
        .scaleEffect(pressed && !reduceMotion ? 0.94 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: pressed)
        .animation(.easeOut(duration: 0.15), value: isOn)
    }

    private func toggle() {
        UISelectionFeedbackGenerator().selectionChanged()
        tap()
    }
}

private struct JournalMoonButtonStyle<Content: View>: ButtonStyle {
    @ViewBuilder let make: (Bool) -> Content
    func makeBody(configuration: Configuration) -> some View {
        make(configuration.isPressed)
    }
}

struct JournalImpactCard: View {
    let impact: JournalImpact
    let behaviours: [JournalBehaviour]
    let startedOn: String?
    let constants: JournalConstants?
    let updating: Bool
    let host: HostName

    var body: some View {
        let paired = behaviours.compactMap { behaviour in
            impact.behaviours.first { $0.key == behaviour.key }.map { (name: behaviour.name, impact: $0) }
        }
        let firstDay = startedOn == nil
            || (!paired.isEmpty && paired.allSatisfy {
                $0.impact.status == "insufficient" && $0.impact.yesMornings == 0 && $0.impact.noMornings == 0
            })

        GoopCard {
            HStack(spacing: 8) {
                Text("WHAT MOVES YOUR RECOVERY").goop(.labelCard).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                if updating {
                    Text("UPDATING").goop(.labelMicro).foregroundStyle(Goop.Color.text2)
                        .accessibilityIdentifier("journal-impact-updating")
                }
            }
            if firstDay {
                Text(JournalText.firstDay(minAnswers: constants?.minAnswers))
                    .goop(.bodyMid).foregroundStyle(Goop.Color.legendText)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
                    .accessibilityIdentifier("journal-first-day")
                GoopFootnote(text: JournalText.firstDayFootnote(host: host))
                    .padding(.top, 12)
                    .accessibilityIdentifier("journal-impact-footnote")
            } else {
                let clear = paired.filter { $0.impact.status == "ok" }
                    .sorted { abs($0.impact.difference ?? 0) > abs($1.impact.difference ?? 0) }
                let unclear = paired.filter { $0.impact.status == "unclear" }
                let insufficient = paired.filter { $0.impact.status == "insufficient" }

                VStack(spacing: 0) {
                    ForEach(clear.indices, id: \.self) { index in
                        if index > 0 { GoopDivider(card: true) }
                        resultRow(name: clear[index].name, impact: clear[index].impact)
                    }
                    if !unclear.isEmpty {
                        if !clear.isEmpty { GoopDivider(card: true) }
                        groupRow(JournalText.ImpactGroup.unclear.text(members: unclear, minAnswers: constants?.minAnswers),
                                 identifier: "journal-impact-unclear")
                    }
                    if !insufficient.isEmpty {
                        if !clear.isEmpty || !unclear.isEmpty { GoopDivider(card: true) }
                        groupRow(JournalText.ImpactGroup.insufficient.text(members: insufficient, minAnswers: constants?.minAnswers),
                                 identifier: "journal-impact-insufficient")
                    }
                }
                .padding(.top, 6)
                GoopFootnote(text: JournalText.impactFootnote(windowDays: constants?.windowDays))
                    .padding(.top, 12)
                    .accessibilityIdentifier("journal-impact-footnote")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("journal-impact-card")
    }

    private func resultRow(name: String, impact: JournalImpactBehaviour) -> some View {
        let value = JournalText.impactValue(impact, decimals: 0)
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(name).goop(.bodyMid)
                Text(JournalText.resultNote(impact)).goop(.rowNote).foregroundStyle(Goop.Color.text2)
            }
            Spacer(minLength: 0)
            Text(value.text).goop(.valueMid).foregroundStyle(value.direction == nil ? Goop.Color.text2 : Goop.Color.text1)
            if let direction = value.direction {
                GoopComparison(direction: direction, metric: .recovery)
            }
        }
        .padding(.vertical, 10)
    }

    private func groupRow(_ copy: (title: String, note: String, accessibilityLabel: String), identifier: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(copy.title).goop(.bodyMid)
            Text(copy.note).goop(.rowNote).foregroundStyle(Goop.Color.text2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(copy.accessibilityLabel)
        .accessibilityIdentifier(identifier)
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
