import Foundation
import Testing
@testable import GHealthCore

let fixtureRoot: URL = {
    var url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    while !FileManager.default.fileExists(atPath: url.appendingPathComponent("fixtures/v2/README.md").path) {
        precondition(url.path != "/", "Repository fixtures not found")
        url.deleteLastPathComponent()
    }
    return url.appendingPathComponent("fixtures/v2")
}()

let responseFixtures: [URL] = {
    let walker = FileManager.default.enumerator(at: fixtureRoot, includingPropertiesForKeys: nil)!
    return walker.compactMap { $0 as? URL }.filter { url in
        url.pathExtension == "json"
            && !["inputs", "scores", "activities", "live", "requests", "recovery", "engine"].contains { url.path.contains("/\($0)/") }
            && !url.lastPathComponent.hasPrefix("book_")
            && !url.path.contains("/profile/put_")
            && !url.path.hasSuffix("/timezone/cases.json")
            && url.lastPathComponent != "preview_parity.json"
            && !["limit_cases.json", "odd_limits.json", "rule_cases.json"].contains(url.lastPathComponent)
    }.sorted { $0.path < $1.path }
}()

func fixture<T: Decodable>(_ name: String, as type: T.Type = T.self) throws -> T {
    try JSONCoding.decoder().decode(type, from: Data(contentsOf: fixtureRoot.appendingPathComponent(name)))
}

@Test(arguments: responseFixtures)
func everyContractFixtureDecodes(_ url: URL) throws {
    let data = try Data(contentsOf: url)
    let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    func roundTrip<T: Codable>(_ type: T.Type) throws {
        let body = try JSONCoding.decoder().decode(type, from: data)
        _ = try JSONCoding.decoder().decode(type, from: JSONCoding.encoder().encode(body))
    }
    switch object["kind"] as? String {
    case "day": try roundTrip(Day.self)
    case "sleep": try roundTrip(Sleep.self)
    case "days": try roundTrip(Days.self)
    case "workouts": try roundTrip(Workouts.self)
    case "heart_rate": try roundTrip(HeartRateBody.self)
    case "status": try roundTrip(Status.self)
    case "profile": try roundTrip(ProfileResponse.self)
    case "snapshot": try roundTrip(Snapshot.self)
    case "brief": try roundTrip(Brief.self)
    case "collect": try roundTrip(Collect.self)
    case "pair": try roundTrip(PairResponse.self)
    case "pair_redeem": try roundTrip(PairRedeemResponse.self)
    case "pair_status": try roundTrip(PairStatusResponse.self)
    case "pair_devices": try roundTrip(PairDevicesResponse.self)
    case "schedule": try roundTrip(Schedule.self)
    case "config": try roundTrip(Config.self)
    case "timezone": try roundTrip(TimezoneResponse.self)
    case "export": try roundTrip(Export.self)
    case "error": try roundTrip(APIError.self)
    case "journal": try roundTrip(Journal.self)
    case "week": try roundTrip(Week.self)
    default: Issue.record("Unknown fixture kind: \(url.lastPathComponent)")
    }
}

@Test func roundTripPreservesSnapshotValues() throws {
    let body: Snapshot = try fixture("preview/snapshot_fresh.json")
    let copy = try JSONCoding.decoder().decode(Snapshot.self, from: JSONCoding.encoder().encode(body))
    #expect(copy.day.recovery.value == 73)
    #expect(copy.status.server.profileId == "ghoops-fixture-profile")
    #expect(copy.day.strain.value == 12.8)
    #expect(copy.sleep.hypnogram?.segments.count == body.sleep.hypnogram?.segments.count)
    #expect(copy.days.days.count == 30)
    #expect(copy.sleep.hypnogram?.segments.isEmpty == false)
}

@Test func recoveryDecodesBaselineAndPenaltyConstants() throws {
    let day: Day = try fixture("day_new_user.json")
    #expect(day.recovery.baseline.hrv.winsorizedValues == 0)
    #expect(day.recovery.baseline.respiratoryRate.winsorizedValues == 1)
    #expect(day.scoreConstants?.baseline?.winsorK == 2.5)
    #expect(day.scoreConstants?.baseline?.madNormalScale == 1.4826)
    #expect(day.scoreConstants?.baseline?.winsorMinValues == 3)
    #expect(day.scoreConstants?.recovery.penaltyOnsetSd == 1.5)
    #expect(day.scoreConstants?.baseline?.nonRemHrSdFloor == 2)
    #expect(day.scoreConstants?.baseline?.nonRemHrMinBpm == 25)
    #expect(day.scoreConstants?.baseline?.nonRemHrMaxBpm == 200)
}

@Test func snapshotDistinguishesNonREMAndRestingHeartRate() throws {
    let snapshot: Snapshot = try fixture("snapshot.json")
    let row = try #require(snapshot.days.days.first { $0.date == snapshot.day.date })
    #expect(row.nonRemHrBpm == 54 && row.restingHrBpm == 56)
    #expect(snapshot.day.recovery.inputs.nonRemHrBpm == 54)
    #expect(snapshot.day.vitals.metrics.nonRemHr.value == 54)
    #expect(snapshot.day.vitals.metrics.restingHr?.value == 56)
    #expect(snapshot.day.vitals.metrics.restingHr?.rangeHigh == 59)
    #expect(snapshot.day.comparison?.metrics["resting_hr_bpm"]?.steady == 1)
    #expect(snapshot.day.strain.restingHrBpm == 56)
    #expect(TrendMetricKey.nonREMHR.value(row) == 54)
    let resting = TrendMetricKey.restingHR
    #expect(resting.value(row) == 56 && resting.vital(in: snapshot.day.vitals)?.rangeHigh == 59)
    #expect(snapshot.day.comparison?.metrics[resting.comparisonKey]?.steady == 1)
    #expect(resting.name == "Resting Heart Rate" && resting.summaryName == "resting heart rate")
    #expect(resting.group == .health && resting.chart == .line && resting.unit == "bpm" && resting.decimals == 0)
}

@Test func restingVitalDecodesFromPreviewsAndIsOptionalOnOlderHosts() throws {
    for name in ["fresh", "stale", "composite"] {
        let snapshot: Snapshot = try fixture("preview/snapshot_\(name).json")
        #expect(snapshot.day.vitals.metrics.restingHr?.position == "within")
        #expect(snapshot.day.vitals.metricsWithRange == 6)
    }
    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("day_full.json"))
    var day = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var vitals = try #require(day["vitals"] as? [String: Any])
    var metrics = try #require(vitals["metrics"] as? [String: Any])
    metrics.removeValue(forKey: "resting_hr")
    vitals["metrics"] = metrics
    day["vitals"] = vitals
    let older = try JSONCoding.decoder().decode(Day.self, from: JSONSerialization.data(withJSONObject: day))
    #expect(older.vitals.metrics.restingHr == nil)
    #expect(older.vitals.metrics.nonRemHr.value == 54)
}

@Test func statusDecodesProfileIDWhenPresent() throws {
    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("status_full.json"))
    let decoder = JSONCoding.decoder()
    #expect(try decoder.decode(Status.self, from: data).server.profileId == "ghoops-fixture-profile")

    var body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var server = try #require(body["server"] as? [String: Any])
    for value in [NSNull(), nil] {
        server["profile_id"] = value
        body["server"] = server
        let olderBody = try JSONSerialization.data(withJSONObject: body)
        #expect(try decoder.decode(Status.self, from: olderBody).server.profileId == nil)
    }
}

@Test func additiveEvolutionAndMissingArrays() throws {
    var object = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fixtureRoot.appendingPathComponent("day_full.json"))) as? [String: Any])
    object["future_key"] = ["anything": true]
    var recovery = try #require(object["recovery"] as? [String: Any])
    recovery["status"] = "future_status"
    object["recovery"] = recovery
    object.removeValue(forKey: "workouts")
    let day = try JSONCoding.decoder().decode(Day.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(day.recovery.status == .unknown("future_status"))
    #expect(day.workouts.isEmpty)
}

@Test func vo2MaxDecodesFitbitAndEstimateWithTheLevel() throws {
    let day: Day = try fixture("day_vo2_google.json")
    #expect(day.vo2Max.value == 44.5)
    #expect(day.vo2Max.source == "google_health")
    #expect(day.vo2Max.level == "above_average")
    #expect(day.vo2Max.toNextLevel == 5.5)
    #expect(day.vo2Max.restingDays == 14)
    #expect(day.vo2Max.estimate?.value == 51.1)
    #expect(day.vo2Max.estimate?.restingHrBpm == 56)
    #expect(day.vo2Max.estimate?.maxHrBpm == 187)
    #expect(day.vo2Max.estimate?.maxHrSource == "age_predicted_profile")
    #expect(day.scoreConstants?.vo2Max?.group?.ageFrom == 30)
    #expect(day.scoreConstants?.vo2Max?.levels?.aboveAverage == 39.7)

    let days: Days = try fixture("days_full.json")
    #expect(days.days.last?.vo2Max == 51.1)
    #expect(days.days.last?.vo2MaxSource == "ghoops_estimate")
}

@Test func vo2MaxDecodesAnOlderHost() throws {
    let data = Data(#"{"value":44.5,"unit":"ml_per_kg_min","status":"available"}"#.utf8)
    let vo2 = try JSONCoding.decoder().decode(VO2Max.self, from: data)
    #expect(vo2.value == 44.5)
    #expect(vo2.source == nil)
    #expect(vo2.level == nil)
    #expect(vo2.restingDays == nil)
    #expect(vo2.estimate == nil)
    let text = VO2Text(vo2, constants: nil)
    #expect(text.value == "44.5" && text.sourceLabel == nil && text.level == nil)
    let olderDays: Days = try fixture("preview/days_30.json")
    let row = try #require(olderDays.days.last)
    #expect(row.vo2Max == nil && row.vo2MaxSource == nil)
}

@Test(arguments: [
    ("default", "snapshot_vo2_estimate", "ghoops_estimate", "high", nil, nil, 51.1),
    ("vo2_building", "snapshot_vo2_building", nil, nil, nil, Reason.insufficientRestingHr, nil),
    ("vo2_google", "snapshot_vo2_google", "google_health", "above_average", nil, nil, 44.5),
    ("vo2_nosex", "snapshot_vo2_nosex", "ghoops_estimate", nil, "sex_unset", nil, 51.1)
] as [(String, String, String?, String?, String?, Reason?, Double?)])
func vo2PreviewLoadsTheMatchingCardAndTrend(_ name: String, _ file: String, _ source: String?, _ level: String?, _ levelReason: String?, _ reason: Reason?, _ value: Double?) throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("vo2-preview-\(UUID())")
    let resources = directory.appendingPathComponent("Fixtures")
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.copyItem(at: fixtureRoot.appendingPathComponent("preview/\(file).json"), to: resources.appendingPathComponent("\(file).json"))
    let bundle = try #require(Bundle(url: directory))
    let set = try #require(FixtureSet(rawValue: name))
    let snapshot = try #require(FixtureLoader.load(set, bundle: bundle).cached?.snapshot)
    #expect(snapshot.syntheticFixture == true)
    let vo2 = snapshot.day.vo2Max
    #expect(vo2.source == source && vo2.level == level && vo2.levelReason == levelReason && vo2.reason == reason && vo2.value == value)
    #expect((snapshot.day.scoreConstants?.vo2Max?.levels != nil) == (level != nil))
    let row = try #require(snapshot.days.days.first { $0.date == snapshot.day.date })
    #expect(TrendMetricKey.vo2Max.value(row) == value && row.vo2MaxSource == source)
    if name == "vo2_google" {
        #expect(snapshot.days.days.first { $0.date == "2026-03-07" }?.vo2MaxSource == "ghoops_estimate")
        #expect(snapshot.days.days.first { $0.date == "2026-03-08" }?.vo2MaxSource == "google_health")
    }
}

@Test func acceptsFractionalProviderTimes() throws {
    let date = try JSONCoding.decoder().decode(Date.self, from: Data("\"2026-03-10T06:29:35.600Z\"".utf8))
    #expect(abs(date.timeIntervalSince1970 - 1773124175.6) < 0.001)
}

@Test func goopFieldsDecodeAndRoundTrip() throws {
    let snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
    #expect(snapshot.day.comparison?.metrics["hrv_rmssd_ms"]?.mean != nil)
    #expect(snapshot.sleep.stageTypical?.light.lowMinutes == 196)
    #expect(snapshot.day.sleep.stageTypical?.light.lowMinutes == 196)
    let row = try #require(snapshot.days.days.last)
    #expect(row.zones13Minutes == 27)
    #expect(row.zones45Minutes == 33)
    #expect(row.strengthMinutes == 0)
    #expect(row.restorativeMinutes == 201)
    #expect(row.sleepConsistency == 87)
    let copy = try JSONCoding.decoder().decode(Snapshot.self, from: JSONCoding.encoder().encode(snapshot))
    #expect(copy.days.days.last?.zones13Minutes == 27)
    #expect(copy.day.comparison?.metrics["hrv_rmssd_ms"]?.mean == snapshot.day.comparison?.metrics["hrv_rmssd_ms"]?.mean)
    let newUser: Day = try fixture("day_new_user.json")
    #expect(newUser.comparison?.metrics.values.allSatisfy { $0.mean == nil } == true)
}

@Test func olderServerOmitsGoopFields() throws {
    var day = try #require(JSONSerialization.jsonObject(with: Data(contentsOf: fixtureRoot.appendingPathComponent("day_full.json"))) as? [String: Any])
    day.removeValue(forKey: "comparison")
    day.removeValue(forKey: "strength_minutes")
    var sleep = try #require(day["sleep"] as? [String: Any])
    sleep.removeValue(forKey: "stage_typical")
    day["sleep"] = sleep
    let decoded = try JSONCoding.decoder().decode(Day.self, from: JSONSerialization.data(withJSONObject: day))
    #expect(decoded.comparison == nil)
    #expect(decoded.strengthMinutes == nil)
    #expect(decoded.sleep.stageTypical == nil)
}

@Test func daysDecodeOptionalNonRemHeartRate() throws {
    let days: Days = try fixture("days_full.json")
    let row = try #require(days.days.first { $0.date == "2026-03-10" })
    #expect(row.nonRemHrBpm == 54)

    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("days_full.json"))
    var body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    var rows = try #require(body["days"] as? [[String: Any]])
    for index in rows.indices { rows[index].removeValue(forKey: "non_rem_hr_bpm") }
    body["days"] = rows
    let older = try JSONCoding.decoder().decode(Days.self, from: JSONSerialization.data(withJSONObject: body))
    #expect(older.days.count == days.days.count)
    #expect(older.days.allSatisfy { $0.nonRemHrBpm == nil })
}

@Test func journalKeepsSnakeCaseAnswerKeys() throws {
    let journal: Journal = try fixture("journal/journal_basic.json")
    #expect(journal.behaviours.map(\.key) == ["alcohol", "late_caffeine", "late_meal"])
    #expect(journal.entry(on: "2026-03-09")?.answers == ["sauna": true])
    #expect(journal.entry(on: "2026-02-10")?.answers["late_meal"] == true)
    let copy = try JSONCoding.decoder().decode(Journal.self, from: JSONCoding.encoder().encode(journal))
    #expect(copy == journal)
}

@Test func missingValuesBlankEveryBlock() throws {
    var snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
    FixtureLoader.blankValueBlocks(&snapshot)
    let kickboxing = snapshot.day.workouts[0]
    #expect(kickboxing.id == "7000000000000000002" && kickboxing.strain == nil)
    #expect(snapshot.workouts.workouts.first { $0.id == kickboxing.id }?.strain == nil)
    #expect(snapshot.day.sleep.timeInBedMinutes == nil && snapshot.sleep.timeInBedMinutes == nil)
    #expect(snapshot.day.sleep.bedtime != nil && snapshot.day.sleep.wakeTime != nil)
    #expect(snapshot.day.strain.hrCoverage == nil && snapshot.day.strain.avgHrBpm == nil)
    let effort = try #require(snapshot.day.workouts.last)
    #expect(effort.id == "effort-2026-03-10T09:05:00Z" && effort.category == "detected" && effort.strain == nil)
    #expect(effort.end.timeIntervalSince(effort.start) == 35 * 60)
    #expect(snapshot.day.recovery.value == 73)
}

@Test func errorDecodesWhenStoreTimezoneIsUnknown() throws {
    let known: APIError = try fixture("errors/store_unavailable.json")
    #expect(known.timezone == "Europe/London")
    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("errors/store_unavailable.json"))
    var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    object["timezone"] = NSNull()
    let body = try JSONCoding.decoder().decode(APIError.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(body.timezone == nil)
    #expect(body.error.code == "store_unavailable")
}

@Test func timezoneResponseDecodesKnownAndUnsetZones() throws {
    let known: TimezoneResponse = try fixture("commands/timezone_show.json")
    #expect(known.schemaVersion == 3)
    #expect(known.timezone == "Asia/Singapore" && known.providerTimezone == "Asia/Singapore")
    #expect(known.storePresent && known.zonesMatch == true && known.changed == nil)

    let raw = Data(#"{"schema_version":3,"kind":"timezone","source":"google_health_v4","generated_at":"2026-03-10T14:30:00Z","timezone":null,"provider_timezone":null,"zones_match":null,"store_present":false}"#.utf8)
    let unset = try JSONCoding.decoder().decode(TimezoneResponse.self, from: raw)
    #expect(unset.timezone == nil && unset.providerTimezone == nil && unset.zonesMatch == nil && !unset.storePresent)
}
