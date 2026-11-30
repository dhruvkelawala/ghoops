import Foundation

/// The Mac's `journal` body (journal-spec §6.1). The owner's private answers; never shown to agents.
public struct Journal: Codable, Sendable, Equatable {
    public var kind: String
    public var generatedAt: Date
    public var defaultDate: String
    public var from: String
    public var to: String
    public var startedOn: String?
    public var behaviours: [JournalBehaviour]
    public var entries: [JournalEntry]
    public var impact: JournalImpact?

    public func entry(on date: String) -> JournalEntry? { entries.first { $0.date == date } }
    public func covers(_ date: String) -> Bool { from <= date && date <= to }
}

public struct JournalImpact: Codable, Sendable, Equatable {
    public var from: String
    public var to: String
    public var behaviours: [JournalImpactBehaviour]
}

public struct JournalImpactBehaviour: Codable, Sendable, Equatable {
    public var key: String
    public var status: String
    public var yesMornings: Int
    public var noMornings: Int
    public var yesMean: Double?
    public var noMean: Double?
    public var difference: Double?
    public var se: Double?
    public var direction: String?
}

public struct JournalBehaviour: Codable, Sendable, Equatable, Identifiable {
    public var key: String
    public var name: String
    public var question: String
    public var id: String { key }
    public init(key: String, name: String, question: String) { self.key = key; self.name = name; self.question = question }
}

public struct JournalEntry: Codable, Sendable, Equatable {
    public var date: String
    public var answers: [String: Bool]
    public var updatedAt: Date
    public init(date: String, answers: [String: Bool], updatedAt: Date) { self.date = date; self.answers = answers; self.updatedAt = updatedAt }
}

/// Answers sent to `PUT /v2/journal/<date>`.
public struct JournalBody: Codable, Sendable, Equatable {
    public var answers: [String: Bool]
    public init(answers: [String: Bool]) { self.answers = answers }
}

public struct JournalEntryResponse: Codable, Sendable {
    public var schemaVersion: Int
    public var kind: String
    public var date: String
    public var entry: JournalEntry?
}
