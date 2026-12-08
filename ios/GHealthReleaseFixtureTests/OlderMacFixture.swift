import GHealthCore
import XCTest

final class OlderMacFixture: XCTestCase {
    @MainActor
    func testSeedOlderMacSnapshot() async throws {
        continueAfterFailure = false
        let bundle = Bundle.main
        let suite = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "SharedAppGroup") as? String)
        let group = try XCTUnwrap(bundle.object(forInfoDictionaryKey: "SharedKeychainGroup") as? String)
        let directory = try XCTUnwrap(FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: suite))
        XCTAssertNil(PairingRepository.current(accessGroup: group, suiteName: suite))
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "snapshot_fresh", withExtension: "json"))
        var snapshot = try JSONCoding.decoder().decode(Snapshot.self, from: Data(contentsOf: fixture))
        snapshot.syntheticFixture = nil
        snapshot.status.syntheticFixture = nil
        snapshot.day.syntheticFixture = nil
        snapshot.sleep.syntheticFixture = nil
        snapshot.days.syntheticFixture = nil
        snapshot.workouts.syntheticFixture = nil
        // An older host sends no profile, so the PROFILE sheet never covers Home in this Release run (onboarding-spec §3.3).
        snapshot.status.profile = nil

        let offline = try XCTUnwrap(URL(string: "https://127.0.0.1:1"))
        let pairing = PairingRepository(suiteName: suite, accessGroup: group)
        let record = PairingRecord(url: offline, credential: UUID().uuidString, name: "Fixture Mac",
                                   profileId: snapshot.status.server.profileId)
        let store = SnapshotStore(directory: directory, pairedMac: { record.mac })
        try await pairing.save(record)
        _ = try await store.save(JSONCoding.encoder().encode(snapshot), from: record.mac, fetchedAt: .now)

    }
}
