import Foundation

public enum JournalTap {
    /// A tap replaces the entire date's answers, retaining answers for hidden behaviours.
    public static func body(for date: String, stored: JournalEntry?, pending: [JournalPatch], key: String, isOn: Bool) -> JournalBody {
        var answers = pending.last { $0.date == date }?.answers ?? stored?.answers ?? [:]
        answers[key] = isOn ? true : nil
        return JournalBody(answers: answers)
    }
}

/// The phone's answers for one date, shown over `snapshot.journal` until the Mac's copy arrives.
public struct JournalPatch: Codable, Sendable, Equatable {
    public var date: String
    public var answers: [String: Bool]
    public var updatedAt: Date
    public init(date: String, answers: [String: Bool], updatedAt: Date) { self.date = date; self.answers = answers; self.updatedAt = updatedAt }
    public func apply(to journal: Journal) -> Journal {
        var journal = journal
        journal.entries.removeAll { $0.date == date }
        if !answers.isEmpty { journal.entries.append(JournalEntry(date: date, answers: answers, updatedAt: updatedAt)) }
        journal.entries.sort { $0.date < $1.date }
        return journal
    }
}

extension ChangeBuilder {
    public static func journal(date: String, body: JournalBody, serverURL: String, now: Date) -> PendingChange {
        PendingChange(kind: .journal, request: .putJournal(date, body), targets: ["journal-\(date)"], cycleDates: [],
                      name: JournalText.dateLabel(date),
                      journalPatch: JournalPatch(date: date, answers: body.answers, updatedAt: now), serverURL: serverURL, createdAt: now)
    }
}
