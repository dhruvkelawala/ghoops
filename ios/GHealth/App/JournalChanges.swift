import Foundation
import GHealthCore

extension AppModel {
    var journal: Journal? {
        guard let journal = cached?.snapshot.journal, !journal.behaviours.isEmpty else { return nil }
        return stagedJournalChanges.compactMap(\.journalPatch).reduce(journal) { $1.apply(to: $0) }
    }

    func journalStatus(on date: String) -> GoopActivity.Status? { changeStatus(for: "journal-\(date)") }

    var journalImpactUpdating: Bool {
        !stagedJournalChanges.isEmpty || pending.contains { $0.kind == .journal }
    }

    func openJournal(date: String? = nil) {
        guard let journal else { return }
        if let date {
            journalSheetDate = date
            return
        }
        let oldest = JournalSheet.oldestEditableDate(journal: journal, limits: editLimits)
        let candidate = JournalText.openingDay(at: isFixture ? now : .now, defaultDate: journal.defaultDate)
        journalSheetDate = max(oldest, min(journal.defaultDate, candidate))
    }

    func tapJournal(_ date: String, key: String) {
        guard let journal, let stored = serverCached?.snapshot.journal else { return }
        let isOn = journal.entry(on: date)?.answers[key] != true
        let patches = (pending + stagedJournalChanges).compactMap(\.journalPatch)
        let body = JournalTap.body(for: date, stored: stored.entry(on: date), pending: patches, key: key, isOn: isOn)
        stagedJournalChanges.append(ChangeBuilder.journal(date: date, body: body, serverURL: changeServerURL, now: .now))
        if stagedJournalChanges.count == 1 {
            let pass = changePass
            Task { await saveJournalTaps(pass: pass) }
        }
    }

    private func saveJournalTaps(pass: UUID) async {
        while changePass == pass, let change = stagedJournalChanges.first {
            do {
                try await submit(change)
                clearError(.saveJournal)
            } catch {
                guard changePass == pass else { return }
                reportError(error, context: .saveJournal)
            }
            guard changePass == pass else { return }
            stagedJournalChanges.removeFirst()
        }
    }
}
