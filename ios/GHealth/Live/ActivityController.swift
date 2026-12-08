import Foundation
import GHealthCore
import Observation
import UIKit

@MainActor @Observable final class ActivityController {
    var session: ActivitySession? { get { saved.session } set { saved.session = newValue } }
    /// Saved activities for the paired Mac. Rows for another Mac, or for no known Mac, are in `held`.
    var local: [LocalActivity] { saved.local.filter { mac?.matches($0.mac) == true } }
    /// Unsent activities for another Mac or no known Mac. They are never sent automatically.
    var held: [LocalActivity] { saved.local.filter { $0.uploadState == .pending && mac?.matches($0.mac) != true } }
    var waitingForCurrentMac: Int {
        local.count(where: { $0.uploadState != .uploaded }) + (mac?.matches(session?.mac) == true ? 1 : 0)
    }
    private(set) var mac: PairedMac?
    var connection: HeartRateConnection = .searching
    var pickerPresented = false
    var livePresented = false
    var highlightEnd = false
    var tooShort = false
    var error: String? { get { saved.error } set { saved.error = newValue } }
    var now = Date.now
    var recentWorkouts: [Workout] = []
    /// Called after a session is saved; `ended` is true only when the person just ended it.
    var onSaved: ((LocalActivity, Bool) -> Void)?
    var appActive = true
    private var canSend = false
    var onProfileMismatch: (() -> Void)?
    /// The paired host's display name, read from AppModel (host-name-spec §5.2).
    var hostName: () -> HostName = { .unknown }
    var estimator = LiveEstimator(restingHR: nil, maximumHR: nil, model: nil)
    private let liveStatus = ActivityLiveStatus()
    private let reminders: ActivityReminderNotifications?
    private var remindedWorkoutID: String?
    private let store: ActivityStore
    private let saved: ActivityPersistence
    private var source: any HeartRateSource
    private var clock: Task<Void, Never>?
    private var lastSave = Date.distantPast
    private var retryAt: Date?
    private var fixtureDate: Date?
    private var fixtureStarted = Date.now
    private var fixture = false
    private var day: Day?
    private var collectorMinutes: Int?
    private var limits: EditLimits?

    init(directory: URL, defaultsSuiteName: String? = nil, source: (any HeartRateSource)? = nil, reminders: ActivityReminderNotifications? = nil) {
        store = ActivityStore(directory: directory, defaultsSuiteName: defaultsSuiteName)
        saved = ActivityPersistence(store: store)
        self.source = source ?? BluetoothHeartRateSource()
        self.reminders = reminders
        bindSource()
    }
    var estimate: LiveEstimate? { session.map { estimator.estimate($0, now: now) } }
    var elapsed: String { Self.time(session?.elapsed(at: now) ?? 0) }
    static func time(_ seconds: TimeInterval) -> String {
        let n = max(0, Int(seconds)); return String(format: "%d:%02d:%02d", n / 3600, n / 60 % 60, n % 60)
    }
    func configure(day: Day?, collectorMinutes: Int?, limits: EditLimits?, mac: PairedMac?, api: (any ActivityAPI)?, fixture: Bool, now: Date) async {
        self.fixture = fixture
        await bind(mac, api: api)
        updateRates(day, collectorMinutes: collectorMinutes, limits: limits)
        if fixture {
            fixtureDate = now; fixtureStarted = .now; self.now = now
            #if DEBUG
            source.stop(); source = FixtureHeartRateSource(series: [72]); bindSource()
            #endif
        } else {
            await retrySavedData()
        }
        await updateLiveStatus()
        clock?.cancel()
        clock = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self else { return }
                await self.tick()
            }
        }
    }
    /// Ties uploads, deletes and new sessions to one pairing. `nil` means unpaired.
    func bind(_ mac: PairedMac?, api: (any ActivityAPI)?) async {
        self.mac = mac
        canSend = mac != nil && api != nil
        await store.bind(mac, api: api)
    }
    func clearForUnpair(discarding mac: PairedMac?) async throws {
        try await store.deleteUploaded(now: now)
        if let mac {
            let discarded = session.flatMap { mac.matches($0.mac) ? $0 : nil }
            if discarded != nil { session = nil }
            do { try await store.discardPending(for: mac, now: now) }
            catch {
                if let discarded { session = discarded }
                throw error
            }
            if let discarded {
                reminders?.update(session: nil, at: now)
                source.stop(); livePresented = false
                await liveStatus.end(session: discarded, estimate: estimator.estimate(discarded, now: now), now: now, saved: false, host: hostName())
            }
        }
        saved.local = try await store.activities(now: now)
        error = nil
    }
    func stampProfile(for mac: PairedMac) async throws {
        session?.stampProfile(for: mac)
        try await store.stampProfile(for: mac, now: now)
        saved.local = try await store.activities(now: now)
    }
    func retrySavedData() async {
        guard !fixture, await saved.restore(now: now, protectedDataAvailable: UIApplication.shared.isProtectedDataAvailable) else { return }
        reminders?.update(session: session, at: now)
        if let restored = session, restored.state == .ended { await finishRestored(restored) }
        if session != nil { source.start() }
        presentRemindedWorkout()
    }
    /// Keeps the Mac's numbers for the next session: rates for the estimate and `status.edit_limits` for its length.
    func updateRates(_ day: Day?, collectorMinutes: Int?, limits: EditLimits?) {
        self.collectorMinutes = collectorMinutes
        self.limits = limits
        self.day = day
        estimator = LiveEstimator(restingHR: day?.strain.restingHrBpm.map(Double.init), maximumHR: day?.strain.maxHrBpm.map(Double.init), model: day?.scoreConstants?.strain)
    }
    func openPicker(workouts: [Workout]) {
        guard session == nil else { livePresented = true; return }
        recentWorkouts = workouts; pickerPresented = true; source.start()
    }
    func openFromReminder(workoutID: String) {
        remindedWorkoutID = workoutID
        presentRemindedWorkout()
    }
    private func presentRemindedWorkout() {
        guard let session, session.state != .ended, session.id == remindedWorkoutID else { return }
        remindedWorkoutID = nil
        livePresented = true
    }
    func closePicker() { if session == nil { source.stop() } }
    func didEnterBackground() {
        appActive = false
        if session == nil { source.stop() }
    }
    func didBecomeActive() {
        appActive = true
        if pickerPresented && session == nil { source.start() }
    }
    func connect(id: UUID) { source.connect(id: id) }
    func start(sport: ActivitySport, cycleDate: String) async {
        guard session == nil else { return }
        await retrySavedData()
        guard await saved.start(makeSession(sport: sport, start: now, cycleDate: cycleDate), now: now, protectedDataAvailable: UIApplication.shared.isProtectedDataAvailable) else { return }
        reminders?.update(session: session, at: now)
        pickerPresented = false; livePresented = true; source.start()
        await persist()
    }
    func togglePause() async {
        guard var s = session else { return }
        if s.state == .paused { s.resume(at: now) } else { s.pause(at: now) }
        session = s
        reminders?.update(session: s, at: now)
        await persist()
    }
    func finish() async {
        guard var s = session else { return }
        let save = s.finish(at: now)
        if save {
            let entry = estimator.localActivity(s, now: now)
            do {
                try await store.save(entry, now: now)
                saved.local = try await store.activities(now: now)
                error = nil
                try await store.clearSession()
                await closeSession(s, saved: true)
                onSaved?(entry, true)
                await retryUploads()
            } catch { savedDataFailed(error, context: .saveActivity) }
        } else {
            do { try await store.clearSession() } catch { savedDataFailed(error); return }
            await closeSession(s, saved: false)
            tooShort = true
            Task { [weak self] in try? await Task.sleep(for: .seconds(4)); self?.tooShort = false }
        }
    }
    private func closeSession(_ ended: ActivitySession, saved: Bool) async {
        source.stop(); session = nil; livePresented = false
        reminders?.update(session: nil, at: now)
        if !fixture { await liveStatus.end(session: ended, estimate: estimator.estimate(ended, now: now), now: now, saved: saved, host: hostName()) }
    }
    func retryUploads() async {
        guard !fixture, canSend else { return }
        let reportMismatch = onProfileMismatch
        do {
            let failed = try await store.retry(now: now)
            saved.local = try await store.activities(now: now)
            retryAt = failed ? now.addingTimeInterval(30) : nil
            error = nil
        } catch ClientError.profileMismatch {
            retryAt = nil
            reportMismatch?()
        } catch { savedDataFailed(error); retryAt = now.addingTimeInterval(30) }
    }
    func adoptHeld(_ ids: Set<String>) async {
        do {
            try await store.adopt(ids: ids, now: now)
            saved.local = try await store.activities(now: now)
            error = nil
            await retryUploads()
        } catch { savedDataFailed(error) }
    }
    func discardHeld(_ ids: Set<String>) async {
        do {
            try await store.discard(ids: ids, now: now)
            saved.local = try await store.activities(now: now)
            error = nil
        } catch { savedDataFailed(error) }
    }
    func delete(workout: Workout) async throws {
        let id = workout.id.replacingOccurrences(of: "goop-", with: "")
        let reportMismatch = onProfileMismatch
        do {
            if !fixture {
                guard canSend else { throw ClientError.unauthorized }
                try await store.deleteOnMac(id: id, now: now)
            } else { try await store.delete(id: id, now: now) }
        } catch ClientError.profileMismatch {
            reportMismatch?()
            throw ClientError.profileMismatch
        } catch {
            if SavedDataError.isPermissionError(error) { throw SavedDataError(error, area: .activities) }
            throw error
        }
        saved.local.removeAll { $0.id == id }
        error = nil
    }
    func removeLocal(id: String) async throws {
        let uuid = id.hasPrefix("goop-") ? String(id.dropFirst(5)) : id
        do { try await store.delete(id: uuid, now: now) }
        catch {
            if SavedDataError.isPermissionError(error) { throw SavedDataError(error, area: .activities) }
            throw error
        }
        saved.local.removeAll { $0.id == uuid }
        error = nil
    }
    func merged(_ workouts: [Workout]) -> [Workout] { ActivityMerge.workouts(server: workouts, local: local, now: now) }
    func localEntry(_ id: String) -> LocalActivity? { local.first { "goop-\($0.id)" == id } }
    func settledNote(for workout: Workout, server: Workout?) -> String? {
        guard let server else { return nil }
        return localEntry(workout.id)?.settledNote(for: server, now: now)
    }
    func message(for workout: Workout, server: Workout?) -> String? {
        guard let local = localEntry(workout.id) else { return nil }
        if let server, local.isFinal(server, now: now) { return nil }
        switch local.uploadState {
        case .pending: return "Saved on your phone. It will be sent to \(hostName().phrase) when it can be reached."
        case .uploaded: return EngineText.uploadedNote(collectorMinutes: collectorMinutes, host: hostName())
        case .rejected: return "\(hostName().subject) could not save this activity."
        }
    }
    private func bindSource() {
        source.onState = { [weak self] in self?.connection = $0 }
        source.onSample = { [weak self] sample in
            guard let self, var s = self.session else { return }
            if !self.fixture { self.now = sample.t }
            s.append(HeartRateSample(t: self.now, bpm: sample.bpm)); self.session = s
            Task { await self.tick() }
        }
    }
    private func tick() async {
        now = fixtureDate.map { $0.addingTimeInterval(Date.now.timeIntervalSince(fixtureStarted)) } ?? .now
        if let s = session {
            reminders?.update(session: s, at: now)
            if s.limitReached(at: now) { await finish() }
            else if now.timeIntervalSince(lastSave) >= 15 { await persist() }
        }
        await updateLiveStatus()
        if let retryAt, now >= retryAt, !fixture, appActive { await retryUploads() }
    }
    func persist() async {
        await updateLiveStatus()
        guard let session else { return }
        await saveSession(session)
    }
    private func saveSession(_ session: ActivitySession) async {
        do { try await store.saveSession(session, now: now); lastSave = now; error = nil }
        catch { savedDataFailed(error, context: .saveSession) }
    }
    private func savedDataFailed(_ failure: Error, context: ErrorCopy.Context = .savedActivities) {
        saved.failed(failure, protectedDataAvailable: UIApplication.shared.isProtectedDataAvailable, context: context)
    }
    private func updateLiveStatus() async {
        guard var session else { return }
        let estimate = estimator.estimate(session, now: now)
        let projected = session.target?.projected(liveTrimp: estimate.trimp, scale: estimate.scale)
        let reached = session.target?.update(projected: projected) ?? false
        self.session = session
        if reached {
            await saveSession(session)
            if appActive { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        }
        if !fixture { await liveStatus.update(session: session, estimate: estimate, now: now, targetReached: reached, appActive: appActive, host: hostName()) }
    }
    private func makeSession(sport: ActivitySport, start: Date, cycleDate: String?) -> ActivitySession {
        var session = ActivitySession(sport: sport, now: start, cycleDate: cycleDate, limits: limits, mac: mac)
        session.target = day.flatMap { SessionTarget.make(day: $0, sessionStart: start) }
        return session
    }
    private func finishRestored(_ s: ActivitySession) async {
        if s.savable(at: now) {
            do { try await store.save(estimator.localActivity(s, now: now), now: now); saved.local = try await store.activities(now: now) }
            catch { savedDataFailed(error); return }
        }
        await liveStatus.end(session: s, estimate: estimator.estimate(s, now: now), now: now, saved: s.savable(at: now), host: hostName())
        do { try await store.clearSession(); session = nil; error = nil } catch { savedDataFailed(error) }
    }
    #if DEBUG
    func seedFixture(_ name: String) async -> Workout? {
        if name == "held" {
            await seedHeldFixture()
            return nil
        }
        let settled = name == "ended_settled"
        let seedName = settled ? "ended_estimate" : name
        guard let url = Bundle.main.url(forResource: seedName, withExtension: "json", subdirectory: "Fixtures/live"), let data = try? Data(contentsOf: url), let seed = try? JSONDecoder().decode(LiveSeed.self, from: data) else { return nil }
        let end = settled ? now.addingTimeInterval(-3600) : now
        var s = makeSession(sport: .sport(seed.sport), start: end.addingTimeInterval(-seed.startOffset), cycleDate: day?.date)
        for (i, bpm) in seed.bpm.enumerated() { s.append(.init(t: s.start.addingTimeInterval(Double(i)), bpm: bpm)) }
        if name == "paused" { s.pause(at: s.start.addingTimeInterval(760)) }
        if name.hasPrefix("ended_") {
            s.finish(at: end)
            var entry = estimator.localActivity(s, now: end)
            entry.uploadState = seedName == "ended_estimate" ? .uploaded : .pending
            if settled { entry.upload.live?.strainEstimate = 8.4 }
            do { try await store.save(entry, now: now) }
            catch { savedDataFailed(error); return nil }
            saved.local = [entry]
            onSaved?(entry, false)
            if settled {
                var workout = entry.workout()
                workout.confidence = .high
                workout.strain = 7.9
                workout.origin = "live"
                return workout
            }
        } else {
            session = s; livePresented = true
            source.stop(); source = FixtureHeartRateSource(series: name == "no_hr" || name == "stale" ? [] : [seed.bpm.last ?? 72] + Array(seed.bpm.suffix(59))); bindSource(); source.start()
        }
        return nil
    }
    private func seedHeldFixture() async {
        let other = PairedMac(url: "https://mac-a.invalid", name: "Studio B")
        let entries: [(String, String, TimeInterval, PairedMac?)] = [
            ("BOXING", "Fixture unsent boxing", 7200, other),
            ("RUNNING", "Fixture unsent run", 3600, other),
            ("WALKING", "Fixture unsent walk", 10800, nil),
        ]
        do {
            for (sport, name, secondsAgo, origin) in entries {
                let end = now.addingTimeInterval(-secondsAgo)
                let upload = ActivityUpload(id: UUID().uuidString, exerciseType: sport, displayName: name, start: end.addingTimeInterval(-1800), end: end)
                try await store.save(LocalActivity(upload: upload, cycleDate: day?.date, mac: origin), now: now)
            }
            saved.local = try await store.activities(now: now)
        } catch { savedDataFailed(error) }
    }
    private struct LiveSeed: Decodable { var sport: String; var startOffset: Double; var bpm: [Double] }
    #endif
}
