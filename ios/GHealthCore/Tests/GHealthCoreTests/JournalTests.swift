import Foundation
import Testing
@testable import GHealthCore

private let journalServer = "https://fixture.invalid:18780"
private let journalNow = Date(timeIntervalSince1970: 1_773_153_000)

@Test func snapshotCarriesJournalAndOlderMacsOmitIt() throws {
    let snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
    let journal = try #require(snapshot.journal)
    #expect(journal.behaviours.count == 3 && journal.covers("2026-03-09") && !journal.covers("2026-03-11"))
    var object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fixtureRoot.appendingPathComponent("preview/snapshot_fresh.json"))) as? [String: Any])
    #expect(journal.startedOn == "2026-02-08" && journal.impact != nil)
    #expect(snapshot.scoreConstants?.journal?.windowDays == 90)
    var constants = try #require(object["score_constants"] as? [String: Any])
    constants["journal"] = ["min_answers": 14]
    object["score_constants"] = constants
    var journalObject = try #require(object["journal"] as? [String: Any])
    journalObject.removeValue(forKey: "started_on")
    journalObject.removeValue(forKey: "impact")
    object["journal"] = journalObject
    let sliceOne = try JSONCoding.decoder().decode(Snapshot.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(sliceOne.journal?.startedOn == nil && sliceOne.journal?.impact == nil)
    #expect(sliceOne.scoreConstants?.journal?.minAnswers == 14 && sliceOne.scoreConstants?.journal?.windowDays == nil)
    #expect(sliceOne.journal?.entries == journal.entries)
    object.removeValue(forKey: "journal")
    let older = try JSONCoding.decoder().decode(Snapshot.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(older.journal == nil)
}

@Test func journalTapKeepsHiddenAnswersAndSendsOnlyAnswers() throws {
    let journal: Journal = try fixture("journal/journal_basic.json")
    let date = "2026-03-09"
    let stored = try #require(journal.entry(on: date))
    let on = JournalTap.body(for: date, stored: stored, pending: [], key: "alcohol", isOn: true)
    #expect(on.answers == ["alcohol": true, "sauna": true])
    let pending = [
        JournalPatch(date: date, answers: ["alcohol": true, "late_caffeine": true, "sauna": true], updatedAt: journalNow),
        JournalPatch(date: "2026-03-10", answers: ["late_meal": true], updatedAt: journalNow)
    ]
    let off = JournalTap.body(for: date, stored: stored, pending: pending, key: "alcohol", isOn: false)
    #expect(off.answers == ["late_caffeine": true, "sauna": true])

    let empty = JournalTap.body(for: date, stored: stored, pending: [
        JournalPatch(date: date, answers: ["alcohol": true], updatedAt: journalNow)
    ], key: "alcohol", isOn: false)
    let json = try JSONCoding.encoder().encode(empty)
    #expect(try JSONSerialization.jsonObject(with: json) as? [String: [String: Bool]] == ["answers": [:]])

    let oldQueueBody = Data(#"{"answers":{"sauna":false},"if_updated_at":"2026-03-10T08:00:00Z"}"#.utf8)
    let decoded = try JSONCoding.decoder().decode(JournalBody.self, from: oldQueueBody)
    let encoded = try JSONCoding.encoder().encode(decoded)
    #expect(try JSONSerialization.jsonObject(with: encoded) as? [String: [String: Bool]] == ["answers": ["sauna": false]])
}

@Test func journalPatchOverlaysOnlyItsDate() throws {
    let snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
    let journal = try #require(snapshot.journal)
    let date = "2026-03-09"
    let body = JournalTap.body(for: date, stored: journal.entry(on: date), pending: [], key: "late_meal", isOn: true)
    let change = ChangeBuilder.journal(date: date, body: body, serverURL: journalServer, now: journalNow)
    #expect(change.kind == .journal && change.targets == ["journal-2026-03-09"] && change.cycleDates.isEmpty && change.name == "Mon 9 Mar")
    let shown = Overlay.apply([change], to: snapshot)
    #expect(shown.journal?.entry(on: "2026-03-09")?.answers == ["sauna": true, "late_meal": true])
    #expect(shown.journal?.entry(on: "2026-03-06") == snapshot.journal?.entry(on: "2026-03-06"))
    #expect(shown.workouts.workouts.map(\.id) == snapshot.workouts.workouts.map(\.id))
    let cleared = JournalPatch(date: "2026-03-09", answers: [:], updatedAt: journalNow).apply(to: try #require(snapshot.journal))
    #expect(cleared.entry(on: "2026-03-09") == nil)
    let added = JournalPatch(date: "2026-03-08", answers: ["stress": false], updatedAt: journalNow).apply(to: try #require(snapshot.journal))
    #expect(added.entries.map(\.date) == added.entries.map(\.date).sorted())
}

@Test func journalHomeChangesDayAtLondonNoon() throws {
    let formatter = ISO8601DateFormatter()
    let beforeNoon = try #require(formatter.date(from: "2026-07-03T10:59:00Z"))
    let noon = try #require(formatter.date(from: "2026-07-03T11:00:00Z"))
    #expect(JournalText.homeDay(at: beforeNoon) == .lastNight)
    #expect(JournalText.homeDay(at: noon) == .tonight)
    #expect(JournalText.HomeDay.lastNight.date(defaultDate: "2026-03-01") == "2026-02-28")
    #expect(JournalText.HomeDay.tonight.date(defaultDate: "2026-03-01") == "2026-03-01")
}

@Test func journalFootnotesExplainWhichDaysCount() {
    #expect(JournalText.homeFootnote(date: "2026-03-09") ==
            "Mon 9 Mar. Tap only what happened. Anything you don't tap counts as no.")
    let silent = "The day before this Recovery. Anything you don't tap counts as no. Your taps stay on your Mac."
    let preStart = "The day before this Recovery. This day counts only if you tap something. Your taps stay on your Mac."
    #expect(JournalText.recoveryFootnote(date: "2026-03-09", startedOn: "2026-03-09") == silent)
    #expect(JournalText.recoveryFootnote(date: "2026-03-08", startedOn: "2026-03-09") == preStart)
    #expect(JournalText.recoveryFootnote(date: "2026-03-09", startedOn: nil) == preStart)
}

@Test func journalImpactTextUsesOnlyTheMacsNumbers() throws {
    let journal: Journal = try fixture("journal/journal_basic.json")
    let rows = try #require(journal.impact?.behaviours)
    let clear = try #require(rows.first { $0.key == "alcohol" })
    let unclear = try #require(rows.first { $0.key == "late_caffeine" })
    let insufficient = try #require(rows.first { $0.key == "late_meal" })
    #expect(JournalText.impactNote(clear, minAnswers: 12) == "10 yes · 18 no")
    #expect(JournalText.impactNote(unclear, minAnswers: 12) == "No clear difference yet: 13 mornings after yes, 15 after no.")
    #expect(JournalText.impactNote(insufficient, minAnswers: 12) == "4 yes · 24 no · needs 12 of each")
    #expect(JournalText.impactNote(insufficient, minAnswers: nil) == "4 yes · 24 no")
    let disclosure = "Days you didn't tap count as no. Associated with, not caused by. Fewer mornings make it less certain."
    #expect(JournalText.impactFootnote(windowDays: 81) ==
            "Average Recovery after yes minus after no, over the last 81 days. " + disclosure)
    #expect(JournalText.impactFootnote(windowDays: nil) == disclosure)
}

@Test func sharedJournalVectorsDecodeTheReportedFields() throws {
    struct Vectors: Decodable {
        struct Impact: Decodable {
            let name: String
            let expected: JournalImpactBehaviour
        }
        struct Silence: Decodable {
            let name: String
            let yesMornings: Int
            let noMornings: Int
        }
        let cases: [Impact]
        let silenceCases: [Silence]
    }
    let vectors: Vectors = try fixture("scores/journal.json")
    let missing = try #require(vectors.cases.first { $0.name == "no_answers" }?.expected)
    #expect(missing.status == "insufficient" && missing.difference == nil && missing.se == nil)
    let counts = try #require(vectors.silenceCases.first { $0.name == "no_mornings_start_with_the_book" })
    #expect(counts.yesMornings == 4 && counts.noMornings == 24)
}

@Test func journalRollbackNamesTheDate() {
    #expect(RollbackNotice(changeID: UUID(), kind: .journal, name: "Mon 9 Mar", error: .conflict).text == "Your journal for Mon 9 Mar changed on your Mac. Your answers are back as they were.")
    #expect(RollbackNotice(changeID: UUID(), kind: .journal, name: "Mon 9 Mar", error: .rejected).text == "Your Mac couldn't save your journal for Mon 9 Mar. Your answers are back as they were.")
}

@Test func fixtureAPIReplacesJournalAnswersWithoutAPrecondition() async throws {
    let api = FixtureEditAPI(directory: fixtureRoot.appendingPathComponent("preview"), journalEditing: true)
    let snapshot = try await api.snapshot()
    let date = "2026-03-09"
    #expect(snapshot.journal?.entry(on: date)?.answers == ["sauna": true])
    let body = JournalBody(answers: ["alcohol": true])
    let entry = try await api.putJournal(date: date, body)
    #expect(entry?.answers == body.answers)
    #expect(try await api.snapshot().journal?.entry(on: date)?.answers == body.answers)
    await #expect(throws: ClientError.notFound) { _ = try await api.putJournal(date: "2026-04-01", body) }
    #expect(try await api.putJournal(date: date, JournalBody(answers: [:])) == nil)
    #expect(try await api.snapshot().journal?.entry(on: date) == nil)
}
