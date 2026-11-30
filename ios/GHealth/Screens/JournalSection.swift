import SwiftUI
import GHealthCore

struct JournalSection: View {
    @Environment(AppModel.self) private var model
    let journal: Journal
    let recoveryDate: String

    var body: some View {
        let date = JournalText.journalDate(forRecovery: recoveryDate)
        let editable = EditLimits.editable(cycleDate: recoveryDate, defaultDate: model.defaultDate, limits: model.editLimits)
        VStack(alignment: .leading, spacing: 12) {
            Text("Journal").goop(.heading).padding(.horizontal, 4).accessibilityAddTraits(.isHeader)
            GoopCard {
                HStack(spacing: 8) {
                    Text(JournalText.dateLabel(date).uppercased()).goop(.labelCard)
                    Spacer(minLength: 8)
                    JournalSaveLabel(status: model.journalStatus(on: date))
                }.frame(minHeight: 28)
                JournalHabits(journal: journal, date: date, editable: editable) { model.tapJournal(date, key: $0) }
                    .padding(.top, 14)
                GoopFootnote(text: JournalText.recoveryFootnote(date: date, startedOn: journal.startedOn)).padding(.top, 12)
            }
            if recoveryDate == model.defaultDate, let impact = journal.impact {
                BehaviourImpactCard(impact: impact, behaviours: journal.behaviours,
                                    constants: model.cached?.snapshot.scoreConstants?.journal, updating: model.journalImpactUpdating)
            }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("recovery-journal")
    }
}
