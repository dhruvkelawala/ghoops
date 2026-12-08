import Foundation
import Testing
@testable import GHealthCore

@Test func statusDecodesProfileAndAllowsEarlierHosts() throws {
    let full = try #require(try fixture("status_full.json", as: Status.self).profile)
    #expect(full.confirmedAt == nil)
    #expect(full.sex.value == nil)
    #expect(full.sex.options == ["female", "male", "not_stated"])
    #expect(full.fitbitAge == 30)
    #expect(full.age.source == "fitbit_profile")
    #expect(full.maxHr == full.maxHrEstimate)
    #expect(full.sleepBaseNeedMinutes.value == full.sleepBaseNeedMinutes.default)

    let new = try #require(try fixture("status_new_user.json", as: Status.self).profile)
    #expect(new.fitbitAge == nil)
    #expect(new.age.value == nil)
    #expect(new.maxHr.source == "fitbit_zone_peak")

    let data = try Data(contentsOf: fixtureRoot.appendingPathComponent("status_full.json"))
    var body = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    body.removeValue(forKey: "profile")
    let older = try JSONCoding.decoder().decode(Status.self, from: JSONSerialization.data(withJSONObject: body))
    #expect(older.profile == nil)
}

@Test func profileResponseDecodesTheSavedValues() throws {
    let body = try fixture("profile/response.json", as: ProfileResponse.self)
    #expect(body.kind == "profile")
    #expect(body.profile.confirmedAt == body.generatedAt)
    #expect(body.profile.sex.value == "female")
    #expect(body.profile.sex.source == "apple_health")
    #expect(body.profile.birthYear.value == 1991)
    #expect(body.profile.maxHrOverrideBpm.value == nil)
    #expect(body.profile.maxHr.source == "age_predicted_birth_year")
    #expect(body.profile.sleepBaseNeedMinutes.source == "iphone")
}

// MARK: - Draft (onboarding-spec §7 GHealthCore)

private func storedProfile(_ name: String = "status_full.json") throws -> Profile {
    try #require(try fixture(name, as: Status.self).profile)
}

private func savedProfile() throws -> Profile { try fixture("profile/response.json", as: ProfileResponse.self).profile }

private let studio = HostName("Studio")

@Test func draftStartsFromTheHostAndEchoesUntouchedSources() throws {
    var stored = try storedProfile()
    stored.sleepBaseNeedMinutes.value = 480
    stored.sleepBaseNeedMinutes.source = "config"
    let draft = ProfileDraft(profile: stored)
    #expect(draft.sex == nil && draft.birthYear == nil && draft.maxHrOverride == nil)
    let request = draft.request()
    #expect(request.sleepBaseNeedMinutes == 480)
    #expect(request.sources == .init(sex: "default", birthYear: "default", maxHrOverrideBpm: "default", sleepBaseNeedMinutes: "config"))
    #expect(!draft.yearChanged)
    #expect(draft.offersHealth)
}

@Test func choicesSetTheirSources() throws {
    var stored = try storedProfile()
    stored.sleepBaseNeedMinutes.value = 480
    stored.sleepBaseNeedMinutes.source = "config"
    var draft = ProfileDraft(profile: stored)
    draft.choose(.hostDefault)
    #expect(draft.sleepNeed == stored.sleepBaseNeedMinutes.default && draft.sleepNeedSource == "default")
    draft.choose(.own(480))
    #expect(draft.sleepNeedSource == "config", "the stored value keeps its source")
    draft.choose(.own(485))
    #expect(draft.sleepNeedSource == "iphone")
    draft.choose(.measured(192))
    #expect(draft.maxHrOverride == 192 && draft.maxHrOverrideSource == "iphone")
    draft.choose(.estimate)
    #expect(draft.maxHrOverride == nil && draft.maxHrOverrideSource == "default")
    draft.choose(.chosen(1992))
    #expect(draft.birthYear == 1992 && draft.birthYearSource == "iphone" && draft.yearChanged)
    draft.choose(.fitbit)
    #expect(draft.birthYear == nil && draft.birthYearSource == "default" && !draft.yearChanged)
    draft.chooseSex("not_stated")
    #expect(draft.sex == "not_stated" && draft.sexSource == "iphone")
    draft.chooseSex("x")
    #expect(draft.sex == "not_stated", "only the host's options")
}

@Test func appleHealthFillsOnlyUnsetInputs() throws {
    var draft = ProfileDraft(profile: try storedProfile())
    #expect(draft.fill(from: HealthProfileRead(sex: .female, birthYear: 1991)) == .filled)
    #expect(draft.sex == "female" && draft.sexSource == "apple_health")
    #expect(draft.birthYear == 1991 && draft.birthYearSource == "apple_health")
    #expect(!draft.offersHealth)
    #expect(draft.yearChoice == .appleHealth)

    var set = ProfileDraft(profile: try savedProfile())
    set.choose(.chosen(1992))
    #expect(set.fill(from: HealthProfileRead(sex: .male, birthYear: 1980)) == .nothingNew)
    #expect(set.sex == "female" && set.birthYear == 1992)
    set.choose(.appleHealth)
    #expect(set.birthYear == 1980 && set.birthYearSource == "apple_health")
    set.chooseSex("male")
    #expect(set.sexSource == "apple_health", "the row Apple Health reported")

    for read in [HealthProfileRead(sex: .other, birthYear: nil), .nothing] {
        var draft = ProfileDraft(profile: try storedProfile())
        #expect(draft.fill(from: read) == .nothing)
        #expect(draft.request() == ProfileDraft(profile: try storedProfile()).request())
    }
    var other = ProfileDraft(profile: try storedProfile())
    #expect(other.fill(from: HealthProfileRead(sex: .other, birthYear: 1991)) == .filled)
    #expect(other.sex == nil && other.birthYear == 1991)
}

@Test func requestMatchesTheContractBody() throws {
    var draft = ProfileDraft(profile: try storedProfile())
    draft.fill(from: HealthProfileRead(sex: .female, birthYear: 1991))
    draft.choose(.own(480))
    let encoder = JSONCoding.encoder()
    encoder.outputFormatting = .sortedKeys
    let sent = try JSONSerialization.jsonObject(with: encoder.encode(draft.request())) as? NSDictionary
    let expected = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtureRoot.appendingPathComponent("profile/put_valid.json"))) as? NSDictionary
    #expect(sent == expected)
    #expect(sent?["trimp_profile"] == nil)
    #expect(sent?.allKeys.count == 5, "every key is sent, nulls included")
}

@Test func wheelsFollowTheHostsRange() throws {
    var stored = try storedProfile()
    var draft = ProfileDraft(profile: stored)
    #expect(draft.yearWheel.first == stored.birthYear.max && draft.yearWheel.last == stored.birthYear.min)
    #expect(draft.yearWheelStart == stored.birthYear.min + (stored.birthYear.max - stored.birthYear.min) / 2)
    draft.fill(from: HealthProfileRead(sex: nil, birthYear: 1991))
    #expect(draft.yearWheelStart == 1991)
    #expect(draft.maxWheel.first == stored.maxHrOverrideBpm.min && draft.maxWheel.last == stored.maxHrOverrideBpm.max)
    #expect(draft.maxWheelStart == Int(stored.maxHr.value!.rounded()))
    #expect(draft.sleepWheel.first == stored.sleepBaseNeedMinutes.min && draft.sleepWheel.last == stored.sleepBaseNeedMinutes.max)
    #expect(zip(draft.sleepWheel, draft.sleepWheel.dropFirst()).allSatisfy { $1 - $0 == ProfileDraft.sleepStep })
    stored.sleepBaseNeedMinutes.value += 2
    stored.birthYear.value = stored.birthYear.min - 1
    let odd = ProfileDraft(profile: stored)
    #expect(odd.sleepWheel.contains(stored.sleepBaseNeedMinutes.value) && odd.sleepWheelStart == stored.sleepBaseNeedMinutes.value)
    #expect(odd.yearWheel.last == stored.birthYear.value && odd.yearWheelStart == stored.birthYear.value)
}

// MARK: - Text

@Test func mainSheetNotesFollowTheFirstRunPanel() throws {
    let draft = ProfileDraft(profile: try storedProfile())
    for host in [studio, HostName.unknown] {
        #expect(ProfileText.lead(host: host) == "Two things about you. \(host.subject) works out the rest.")
        #expect(ProfileText.footnotes(host: host).last == "\(host.subject) keeps your profile. Change it any time in More.")
    }
    #expect(ProfileText.sexValue(draft.sex) == "Not set")
    #expect(ProfileText.sexNote(draft, host: studio) == "Until you choose, Strain is scored as for men")
    #expect(ProfileText.yearValue(draft) == nil)
    #expect(ProfileText.yearNote(draft, host: studio) == "Using age 30 from your Fitbit profile")
    let max = ProfileText.maxRow(draft, host: studio)
    #expect(max.value == 187 && max.note == "Estimated from age 30")
    #expect(ProfileText.sleepValue(draft) == "7:30" && ProfileText.sleepNote(draft, host: studio) == "Default")
}

@Test func notesAfterAppleHealthAndForEachSource() throws {
    var draft = ProfileDraft(profile: try storedProfile())
    draft.fill(from: HealthProfileRead(sex: .female, birthYear: 1991))
    #expect(ProfileText.sexNote(draft, host: studio) == "From Apple Health")
    #expect(ProfileText.yearNote(draft, host: studio) == "From Apple Health")
    let max = ProfileText.maxRow(draft, host: studio)
    #expect(max.value == nil && max.note == "Studio works this out when you save")
    #expect(ProfileText.maxRow(draft, host: .unknown).note == "Your ghoops host works this out when you save")
    #expect(ProfileText.estimateNote(draft) == "—")
    #expect(ProfileText.healthFootnote(.filled) == "Filled in from Apple Health. ghoops only read them.")
    #expect(ProfileText.healthFootnote(.nothing) == "Apple Health shared nothing. Choose them above.")
    #expect(ProfileText.healthFootnote(.nothingNew) == "Apple Health had nothing new. Choose them above.")
    draft.choose(.measured(192))
    #expect(ProfileText.maxRow(draft, host: studio) == (192, "Your measured maximum"))
    #expect(ProfileText.sourceWords("config", host: studio) == "Set on Studio")
    #expect(ProfileText.sourceWords("config", host: .unknown) == "Set on your ghoops host")
    #expect(ProfileText.sourceWords("iphone", host: studio) == "Chosen on this iPhone")
    #expect(ProfileText.sourceWords("default", host: studio) == "Default")
    draft.chooseSex("not_stated")
    #expect(ProfileText.sexNote(draft, host: studio) == "Strain is scored as for men")
}

@Test func maxNotesForEachHostSource() throws {
    var stored = try storedProfile()
    for (source, note) in [("fitbit_zone_peak", "From Fitbit's heart-rate zones"), ("observed", "Raised by a workout"),
                           ("age_predicted_birth_year", "Estimated from age 30"), ("override", "Your measured maximum")] {
        stored.maxHr.source = source
        #expect(ProfileText.maxRow(ProfileDraft(profile: stored), host: studio).note == note)
    }
    stored.maxHrOverrideBpm.value = 192
    stored.maxHrOverrideBpm.source = "config"
    stored.maxHr = .init(value: 192, source: "override")
    var draft = ProfileDraft(profile: stored)
    #expect(ProfileText.maxRow(draft, host: studio) == (192, "Your measured maximum"))
    draft.choose(.estimate)
    #expect(ProfileText.maxRow(draft, host: studio) == (187, "Estimated from age 30"), "back to the host's estimate")
    #expect(ProfileText.estimateNote(draft) == "187 bpm")
}

@Test func noMaximumAndZoneOnlyNotes() throws {
    var stored = try storedProfile()
    stored.fitbitAge = nil
    stored.age = .init(value: nil, source: nil)
    stored.maxHr = .init(value: nil, source: nil)
    stored.maxHrEstimate = .init(value: nil, source: nil)
    let none = ProfileDraft(profile: stored)
    #expect(ProfileText.yearNote(none, host: studio) == "Needed to score Strain")
    #expect(ProfileText.maxRow(none, host: studio) == (nil, "Not known until you add your year of birth"))
    stored.maxHr = .init(value: 191, source: "fitbit_zone_peak")
    stored.maxHrEstimate = stored.maxHr
    #expect(ProfileText.yearNote(ProfileDraft(profile: stored), host: studio) == "Optional while Fitbit's heart-rate zones give your maximum")
}

@Test func peopleComesFromTheFallbacksPopulation() throws {
    var stored = try storedProfile()
    #expect(ProfileText.people(stored) == "men")
    stored.trimpProfile.fallback = stored.trimpProfile.options.first { $0.population == "female" }!.id
    #expect(ProfileText.people(stored) == "women")
    #expect(ProfileText.sexNote(ProfileDraft(profile: stored), host: studio) == "Until you choose, Strain is scored as for women")
    #expect(ProfileText.sexFootnote(stored, host: studio) == "Studio uses this only to pick baselines, such as the formula behind Strain. Prefer not to say scores Strain as for women and shows VO2 max without fitness levels.")
    stored.trimpProfile.fallback = "unknown"
    #expect(ProfileText.sexFootnote(stored, host: studio) == "Studio uses this only to pick baselines, such as the formula behind Strain. Prefer not to say shows VO2 max without fitness levels.")
    #expect(ProfileText.people(stored) == nil)
    #expect(ProfileText.sexNote(ProfileDraft(profile: stored), host: studio) == nil)
}

@Test func subStepCopy() throws {
    #expect(ProfileText.yearFootnote(host: studio) == "Studio keeps only the year, so your age never goes stale.")
    #expect(ProfileText.maxFootnote(host: studio) == "Studio estimates your maximum from your year of birth and raises it when a workout goes higher. Use a measured maximum only if a test gave you one.")
    #expect(ProfileText.sleepFootnote(host: .unknown) == "Each night's need starts here. Your ghoops host adds time after a hard day or short nights, and takes off naps.")
    #expect(ProfileText.fitbitAgeNote(30) == "Age 30")
    #expect(ProfileText.sexOptionTitle("not_stated") == "PREFER NOT TO SAY")
}

@Test func moreSummaryAndCaption() throws {
    let saved = try savedProfile()
    #expect(ProfileText.moreSummary(saved) == "Female · born 1991 · max 184 bpm · sleep need 8:00")
    #expect(ProfileText.moreCaption(saved, host: studio) == nil)
    var stored = try storedProfile()
    #expect(ProfileText.moreSummary(stored) == "Sex not set · age 30 · max 187 bpm · sleep need 7:30")
    #expect(ProfileText.moreCaption(stored, host: studio) == "Not confirmed yet. Studio is using these.")
    stored.sex.value = "not_stated"
    stored.fitbitAge = nil
    stored.maxHr = .init(value: nil, source: nil)
    #expect(ProfileText.moreSummary(stored) == "Sex not given · max — · sleep need 7:30")
}

@Test func saveFailureSentences() {
    let cases: [(any Error, String)] = [
        (ClientError.offline, "ghoops couldn't reach Studio, so your profile isn't saved. Your choices are kept; save again when Studio is back."),
        (URLError(.cannotConnectToHost), "ghoops couldn't reach Studio, so your profile isn't saved. Your choices are kept; save again when Studio is back."),
        (ClientError.timedOut, "Studio is taking too long, so your profile isn't saved. Your choices are kept."),
        (ProfileRejection(field: .birthYear), "Studio didn't accept your profile. Your choices are kept; check the marked row and save again."),
        (ClientError.rejected, "Studio didn't accept your profile. Your choices are kept; check the marked row and save again."),
        (ClientError.unauthorized, ClientError.unauthorized.message(host: studio)),
        (ClientError.profileMismatch, ClientError.profileMismatch.message(host: studio)),
        (ClientError.rateLimited(retryAfter: 5), ClientError.rateLimited(retryAfter: 5).message(host: studio)),
        (ClientError.storeUnavailable, ClientError.storeUnavailable.message(host: studio)),
        (ClientError.incompatibleVersion, ClientError.incompatibleVersion.message(host: studio)),
        (ClientError.http(500), "Studio couldn't save your profile. Your choices are kept; try again."),
        (MutationError.unreadableResponse, "Studio couldn't save your profile. Your choices are kept; try again."),
    ]
    for (error, sentence) in cases { #expect(ProfileText.saveFailure(error, host: studio) == sentence) }
    #expect(ProfileText.saveFailure(ClientError.offline, host: .unknown).hasPrefix("ghoops couldn't reach your ghoops host,"))
    #expect(ProfileText.rejectionNote(.sex, host: studio) == "Studio didn't accept this choice. Choose again.")
    #expect(ProfileText.rejectionNote(.birthYear, host: studio) == "Studio didn't accept this year. Choose again.")
    #expect(ProfileText.rejectionNote(.maxHrOverrideBpm, host: studio) == "Studio didn't accept this maximum. Choose again.")
    #expect(ProfileText.rejectionNote(.sleepBaseNeedMinutes, host: .unknown) == "Your ghoops host didn't accept this sleep need. Choose again.")
}

@Test func rejectionReadsOnlyTheContractSentence() {
    #expect(ProfileRejection(message: "Invalid profile field: birth_year.").field == .birthYear)
    #expect(ProfileRejection(message: "Invalid profile field: sleep_base_need_minutes.").field == .sleepBaseNeedMinutes)
    #expect(ProfileRejection(message: "Invalid profile field: sources.").field == nil)
    #expect(ProfileRejection(message: "Invalid profile field: body.").field == nil)
    #expect(ProfileRejection(message: "Invalid profile field: birth_year").field == nil, "a changed sentence marks no row")
    #expect(ProfileRejection(message: "invalid profile field: sex.").field == nil)
    #expect(ProfileRejection(message: nil).field == nil)
}

@Test func profileCopyNeverSaysMac() throws {
    var draft = ProfileDraft(profile: try storedProfile())
    var copy = ProfileText.footnotes(host: .unknown) + [ProfileText.lead(host: .unknown), ProfileText.sexFootnote(draft.stored, host: .unknown),
        ProfileText.yearFootnote(host: .unknown), ProfileText.maxFootnote(host: .unknown), ProfileText.sleepFootnote(host: .unknown),
        ProfileText.moreSummary(draft.stored), ProfileText.moreCaption(draft.stored, host: .unknown) ?? ""]
    copy += [ProfileText.sourceWords("config", host: .unknown) ?? ""] + ProfileField.allCases.map { ProfileText.rejectionNote($0, host: .unknown) }
    copy += [ClientError.offline, ClientError.timedOut, ClientError.http(500), ClientError.rejected].map { ProfileText.saveFailure($0, host: .unknown) }
    draft.choose(.chosen(1991))
    copy += [ProfileText.maxRow(draft, host: .unknown).note ?? ""]
    for line in copy { #expect(line.range(of: #"\bMac\b"#, options: .regularExpression) == nil, "\(line)") }
}

// MARK: - Fixture host and client

@Test func fixtureHostAnswersLikeTheHost() async throws {
    let status = try fixture("status_full.json", as: Status.self)
    let api = FixtureProfileAPI(profile: try #require(status.profile), now: status.generatedAt, defaultDate: status.defaultDate)
    let body = try fixture("profile/put_valid.json", as: ProfileRequest.self)
    let answer = try await api.put(profile: body)
    var saved = try savedProfile()
    // The saved fixture came from a host whose config sets `trimp_profile`, so its fallback differs; the rest must match.
    saved.trimpProfile.fallback = answer.trimpProfile.fallback
    #expect(answer.trimpProfile == saved.trimpProfile)
    #expect(answer.sex == saved.sex && answer.birthYear == saved.birthYear && answer.age == saved.age)
    #expect(answer.maxHr == saved.maxHr && answer.maxHrEstimate == saved.maxHrEstimate)
    #expect(answer.sleepBaseNeedMinutes == saved.sleepBaseNeedMinutes && answer.confirmedAt == saved.confirmedAt)
    for name in ProfileField.allCases.map(\.rawValue) where name != "sources" {
        let invalid = try fixture("profile/put_invalid_\(name).json", as: ProfileRequest.self)
        await #expect(throws: ProfileRejection(field: ProfileField(rawValue: name))) { try await api.put(profile: invalid) }
    }
    await api.setMode(.reject("birth_year"))
    await #expect(throws: ProfileRejection(field: .birthYear)) { try await api.put(profile: body) }
    await api.setMode(.offline)
    await #expect(throws: ClientError.offline) { try await api.put(profile: body) }
    #expect(FixtureProfileAPI.Mode(argument: "reject-sex") == .reject("sex"))
    #expect(FixtureProfileAPI.Mode(argument: "timeout") == .timedOut)
}

@Test func profileFixtureSetsShapeTheProfile() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("profile-sets-\(UUID())")
    let resources = directory.appendingPathComponent("Fixtures/profile")
    try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.copyItem(at: fixtureRoot.appendingPathComponent("preview/snapshot_fresh.json"), to: directory.appendingPathComponent("Fixtures/snapshot_fresh.json"))
    try FileManager.default.copyItem(at: fixtureRoot.appendingPathComponent("profile/response.json"), to: resources.appendingPathComponent("response.json"))
    let bundle = try #require(Bundle(url: directory))
    let new = try #require(try FixtureLoader.load(.profileNew, bundle: bundle).cached?.snapshot.status.profile)
    #expect(new.confirmedAt == nil && new.fitbitAge == 30)
    let noMax = try #require(try FixtureLoader.load(.profileNoMax, bundle: bundle).cached?.snapshot)
    #expect(noMax.status.profile?.fitbitAge == nil && noMax.status.profile?.maxHr.value == nil && noMax.status.profile?.maxHrEstimate.value == nil)
    #expect(noMax.day.strain.value == nil)
    let set = try #require(try FixtureLoader.load(.profileSet, bundle: bundle).cached?.snapshot.status.profile)
    #expect(set.confirmedAt != nil && set.sex.value == "female" && set.birthYear.value == 1991 && set.sleepBaseNeedMinutes.source == "iphone")
    #expect(try FixtureLoader.load(.profileOlderHost, bundle: bundle).cached?.snapshot.status.profile == nil)
    #expect(FixtureSet.profileNew.opensProfile && FixtureSet.profileNoMax.opensProfile)
    #expect(!FixtureSet.fresh.opensProfile && !FixtureSet.profileSet.opensProfile)
}

@Test func fixtureAppleHealthReader() async {
    #expect(await FixtureHealthProfileReader(.female).read() == HealthProfileRead(sex: .female, birthYear: 1991))
    #expect(await FixtureHealthProfileReader(.other).read().sex == nil)
    #expect(await FixtureHealthProfileReader(.empty).read() == .nothing)
    #expect(!FixtureHealthProfileReader(.unavailable).isAvailable)
}

extension ClientTests {
    @Test func putProfileSendsTheBodyAndReadsTheRefusedField() async throws {
        let response = try Data(contentsOf: fixtureRoot.appendingPathComponent("profile/response.json"))
        var object = try #require(JSONSerialization.jsonObject(with: response) as? [String: Any])
        object.removeValue(forKey: "synthetic_fixture")
        StubProtocol.state.set(200, try JSONSerialization.data(withJSONObject: object))
        let body = try fixture("profile/put_valid.json", as: ProfileRequest.self)
        let saved = try await stubClient().put(profile: body)
        #expect(saved.sex.value == "female")
        let request = try #require(StubProtocol.state.seen.first)
        #expect(request.httpMethod == "PUT" && request.url?.path == "/v2/profile")
        #expect(try JSONCoding.decoder().decode(ProfileRequest.self, from: #require(request.httpBody)) == body)

        let error = #"{"schema_version":3,"kind":"error","source":"ghoops","generated_at":"2026-03-10T14:30:00Z","timezone":"Europe/London","error":{"code":"invalid_request","message":"Invalid profile field: birth_year."}}"#
        StubProtocol.state.set(400, Data(error.utf8))
        await #expect(throws: ProfileRejection(field: .birthYear)) { try await stubClient().put(profile: body) }
        StubProtocol.state.set(400, Data())
        await #expect(throws: ProfileRejection(field: nil)) { try await stubClient().put(profile: body) }
        StubProtocol.state.fail(.cannotConnectToHost)
        await #expect(throws: ClientError.offline) { try await stubClient().put(profile: body) }
    }
}
