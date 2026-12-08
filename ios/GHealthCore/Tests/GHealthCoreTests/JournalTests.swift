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

@Test func journalOpeningDayChangesAtLondonNoon() throws {
    let formatter = ISO8601DateFormatter()
    let beforeNoon = try #require(formatter.date(from: "2026-07-03T10:59:00Z"))
    let noon = try #require(formatter.date(from: "2026-07-03T11:00:00Z"))
    ReportingZone("America/Los_Angeles").withValue {
        #expect(JournalText.openingDay(at: beforeNoon, defaultDate: "2026-07-03") == "2026-07-02")
        #expect(JournalText.openingDay(at: noon, defaultDate: "2026-07-03") == "2026-07-03")
    }
}

@Test func journalImpactFootnoteUsesOnlyTheMacsWindow() {
    let disclosure = "Days you didn't tap count as no. Associated with, not caused by. Fewer mornings make it less certain."
    #expect(JournalText.impactFootnote(windowDays: 81) ==
            "Average Recovery after yes minus after no, over the last 81 days. " + disclosure)
    #expect(JournalText.impactFootnote(windowDays: nil) == disclosure)
}

@Test func journalSheetCopyUsesReportedCountsAndOptionalMinimum() {
    #expect(JournalText.tapStatus(0) == "Nothing tapped. A normal night.")
    #expect(JournalText.tapStatus(2) == "2 tapped")
    #expect(JournalText.recoveryNote(0) == "Nothing tapped the night before")
    #expect(JournalText.recoveryNote(2) == "2 tapped the night before")

    let on = JournalImpactBehaviour(key: "alcohol", status: "ok", yesMornings: 14, noMornings: 38,
                                    difference: -8.53, direction: "lower")
    #expect(JournalText.resultNote(on) == "14 yes · 38 no")
    #expect(JournalText.impactValue(on, decimals: 0).text == "−9")

    let members = [
        (name: "Screen in bed", impact: JournalImpactBehaviour(key: "screen_in_bed", status: "unclear", yesMornings: 22, noMornings: 30)),
        (name: "Late caffeine", impact: JournalImpactBehaviour(key: "late_caffeine", status: "unclear", yesMornings: 13, noMornings: 39))
    ]
    let unclear = JournalText.ImpactGroup.unclear.text(members: members, minAnswers: 14)
    #expect(unclear.title == "No clear difference yet")
    #expect(unclear.note == "Screen in bed, Late caffeine")
    #expect(unclear.accessibilityLabel == "No clear difference yet. Screen in bed, 22 yes, 30 no. Late caffeine, 13 yes, 39 no.")
    #expect(JournalText.ImpactGroup.unclear.text(members: members, minAnswers: nil).note == unclear.note)

    let short = [(name: "Late meal", impact: JournalImpactBehaviour(key: "late_meal", status: "insufficient", yesMornings: 2, noMornings: 4))]
    let insufficient = JournalText.ImpactGroup.insufficient.text(members: short, minAnswers: 14)
    #expect(insufficient.title == "Needs more nights")
    #expect(insufficient.note == "Late meal. Needs 14 of each.")
    #expect(insufficient.accessibilityLabel == "Needs more nights. Late meal, 2 yes, 4 no. Needs 14 of each.")
    #expect(JournalText.ImpactGroup.insufficient.text(members: short, minAnswers: nil).note == "Late meal")
    #expect(JournalText.firstDay(minAnswers: 14) ==
            "Results appear once a habit has 14 mornings after a tapped night and 14 after an untapped one.")
    #expect(JournalText.firstDay(minAnswers: nil) == "Results appear once a habit has enough mornings after tapped and untapped nights.")
    #expect(JournalText.firstDayFootnote(host: HostName("Studio")) ==
            "Days you didn't tap count as no, from the first day you tap something. Your taps stay on Studio.")
}

@Test func journalAllFixtureEnablesTheCatalogue() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("journal-all-\(UUID())")
    let resources = directory.appendingPathComponent("Fixtures")
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.copyItem(at: fixtureRoot.appendingPathComponent("preview/snapshot_fresh.json"),
                                     to: resources.appendingPathComponent("snapshot_fresh.json"))
    let bundle = try #require(Bundle(url: directory))
    let journal = try #require(FixtureLoader.load(.journalAll, bundle: bundle).cached?.snapshot.journal)
    #expect(journal.behaviours.map(\.key) == ["alcohol", "late_caffeine", "late_meal", "screen_in_bed", "stress", "sick", "travel", "sauna", "cold_exposure", "melatonin"])
    #expect(journal.entry(on: "2026-03-09")?.answers == ["alcohol": true, "screen_in_bed": true])
    let rows = try #require(journal.impact?.behaviours)
    #expect(rows.map(\.key) == journal.behaviours.map(\.key))
    #expect(rows.dropFirst(3).allSatisfy { $0.status == "insufficient" && $0.yesMornings > 0 && $0.noMornings > 0 })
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
    #expect(RollbackNotice(changeID: UUID(), kind: .journal, name: "Mon 9 Mar", error: .conflict).text(host: HostName("Studio")) == "Your journal for Mon 9 Mar changed on Studio. Your answers are back as they were.")
    #expect(RollbackNotice(changeID: UUID(), kind: .journal, name: "Mon 9 Mar", error: .rejected).text(host: .unknown) == "Your ghoops host couldn't save your journal for Mon 9 Mar. Your answers are back as they were.")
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
