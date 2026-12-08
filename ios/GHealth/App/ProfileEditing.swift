import Foundation
import GHealthCore

/// The PROFILE sheet's place in the app: when it opens by itself, where Apple Health comes from, and the save (onboarding-spec §4.1, §4.5).
extension AppModel {
    /// The host's profile; nil from a host built before it, which keeps today's More and never shows the sheet.
    var profile: Profile? { cached?.snapshot.status.profile }

    /// Opens by itself once per pairing, over Home, while the host reports an unconfirmed profile (§4.1).
    var shouldOfferProfile: Bool {
        guard started, let profile, profile.confirmedAt == nil, !profileOffered else { return false }
        #if DEBUG
        if componentGallery || widgetPreview { return false }
        // Fixture sets other than the profile ones keep Home uncovered, so the rest of the UI suite never sees the sheet.
        if let fixtureSet, !fixtureSet.opensProfile { return false }
        #endif
        return tab == .home && homePath.isEmpty && !profilePresented && enrolment == nil && addDay == nil
            && !activity.pickerPresented && !activity.livePresented
    }

    func offerProfile() {
        guard shouldOfferProfile, let key = profileOfferKey else { return }
        profileDefaults.set(true, forKey: key)
        profilePresented = true
    }

    var healthReader: any HealthProfileReader {
        #if DEBUG
        if let healthFixture { return FixtureHealthProfileReader(healthFixture) }
        #endif
        return HealthKitProfileReader()
    }

    /// Sends the draft. On 200 the host's profile replaces the snapshot's and the app refreshes; a failure keeps the draft (§4.5).
    func saveProfile(_ request: ProfileRequest) async throws -> Profile {
        let saved = try await profileAPI().put(profile: request)
        applySavedProfile(saved)
        if !isFixture { Task { await refresh() } }
        return saved
    }

    /// After a 400 the phone refreshes, so the wheels pick up the host's new limits.
    func refreshAfterProfileRejection() async {
        if !isFixture { await refresh() }
    }

    private func profileAPI() throws -> any ProfileAPI {
        #if DEBUG
        if isFixture {
            if let fixtureProfileAPI { return fixtureProfileAPI }
            guard let snapshot = serverCached?.snapshot, let profile = snapshot.status.profile else { throw ClientError.offline }
            let api = FixtureProfileAPI(profile: profile, now: snapshot.generatedAt, defaultDate: snapshot.defaultDate, mode: profileSaveFixture)
            fixtureProfileAPI = api
            return api
        }
        #endif
        guard let credentials, canSendToMac else { throw ClientError.unauthorized }
        return ProfileClient(client: client(for: credentials)) { [weak self] error in
            guard let self, (error as? ClientError)?.invalidatesPairing == true, credentials.samePairing(as: self.credentials) else { return }
            self.invalidatePairing()
        }
    }

    private func applySavedProfile(_ profile: Profile) {
        guard let value = serverCached else { return }
        var snapshot = value.snapshot
        snapshot.status.profile = profile
        applyServerSnapshot(CachedSnapshot(snapshot: snapshot, meta: value.meta), keepBundles: true)
    }

    private var profileOffered: Bool { profileOfferKey.map { profileDefaults.bool(forKey: $0) } ?? true }

    /// An app-group default keyed by the paired URL (§4.1).
    private var profileOfferKey: String? {
        #if DEBUG
        if isFixture { return Self.fixtureProfileOfferKey }
        #endif
        return pairedMac.map { "profile.offered.\($0.url)" }
    }

    private var profileDefaults: UserDefaults {
        #if DEBUG
        if isFixture { return .standard }
        #endif
        return UserDefaults(suiteName: SharedAppGroup.id) ?? .standard
    }

    /// Fixture launches keep their mark in the app's own defaults; `-GHealthProfileReset` clears it.
    static let fixtureProfileOfferKey = "profile.offered.fixture"
}

/// The live client, invalidating the pairing on 401 or a changed profile as a refresh does.
private struct ProfileClient: ProfileAPI {
    let client: APIClient
    let onFailure: @MainActor @Sendable (any Error) -> Void
    func put(profile: ProfileRequest) async throws -> Profile {
        do { return try await client.put(profile: profile) }
        catch {
            await onFailure(error)
            throw error
        }
    }
}
