import Foundation
import UserNotifications
import XCTest
@testable import GHealth
import GHealthCore

/// bedtime-reminder-spec.md §9: what the phone asks iOS for when the switch, permission or plan changes.
@MainActor
final class BedtimeReminderControllerTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "bedtime-reminder-tests"
    private let now = ISO8601DateFormatter().date(from: "2026-03-10T12:00:00Z")!

    override func setUp() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    override func tearDown() async throws {
        UserDefaults().removePersistentDomain(forName: suite)
    }

    /// The synthetic `fresh` plan: 100% bedtime 22:19 on 10 March.
    private func plan() throws -> SleepPlan {
        try XCTUnwrap(FixtureLoader.load(.fresh).cached?.snapshot.day.sleepPlan)
    }

    func testSwitchOnAsksOnceThenSchedulesBeforeTheFullGoal() async throws {
        let fake = FakeScheduling(status: .notDetermined, grants: true)
        let controller = BedtimeReminderController(scheduler: fake, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        XCTAssertEqual(fake.calls, ["status", "request", "status", "add"])
        XCTAssertTrue(controller.enabled)
        XCTAssertTrue(defaults.bool(forKey: BedtimeReminder.enabledKey))
        let request = try XCTUnwrap(fake.added.last)
        XCTAssertEqual(request.identifier, BedtimeReminder.identifier)
        XCTAssertEqual(request.content.title, "Bedtime soon")
        XCTAssertEqual(request.content.body, "Your suggested bedtime is in 30 minutes.")
        XCTAssertEqual(request.content.threadIdentifier, "bedtime")
        let trigger = try XCTUnwrap(request.trigger as? UNTimeIntervalNotificationTrigger)
        XCTAssertFalse(trigger.repeats)
        let bedtime = ISO8601DateFormatter().date(from: "2026-03-10T22:19:00Z")!
        XCTAssertEqual(trigger.timeInterval, bedtime.timeIntervalSince(now) - 30 * 60, accuracy: 0.001)
    }

    func testDeniedLeavesTheSwitchOffAndAddsNothing() async throws {
        let fake = FakeScheduling(status: .notDetermined, grants: false)
        let controller = BedtimeReminderController(scheduler: fake, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        XCTAssertFalse(controller.enabled)
        XCTAssertTrue(controller.notificationsDenied)
        XCTAssertTrue(fake.added.isEmpty)
        XCTAssertFalse(fake.calls.contains("add"))

        let before = FakeScheduling(status: .denied, grants: false)
        let again = BedtimeReminderController(scheduler: before, defaults: defaults)
        await again.setEnabled(true, plan: try plan(), now: now)
        XCTAssertFalse(before.calls.contains("request"))
        XCTAssertFalse(again.enabled)
        XCTAssertTrue(again.notificationsDenied)
    }

    func testSwitchOffRemovesThePendingRequest() async throws {
        let fake = FakeScheduling(status: .authorized, grants: true)
        let controller = BedtimeReminderController(scheduler: fake, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        await controller.setEnabled(false, plan: try plan(), now: now)
        XCTAssertEqual(fake.calls.last, "remove")
        XCTAssertFalse(defaults.bool(forKey: BedtimeReminder.enabledKey))
    }

    func testASnapshotWithoutAPlanRemovesTheReminder() async throws {
        let fake = FakeScheduling(status: .authorized, grants: true)
        let controller = BedtimeReminderController(scheduler: fake, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        await controller.reschedule(plan: nil, now: now)
        XCTAssertEqual(fake.calls.suffix(2), ["add", "remove"])
        XCTAssertTrue(controller.enabled)
    }

    func testRevokedLaterKeepsTheChoiceButSchedulesNothing() async throws {
        let fake = FakeScheduling(status: .authorized, grants: true)
        let controller = BedtimeReminderController(scheduler: fake, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        fake.status = .denied
        await controller.refreshPermission(plan: try plan(), now: now)
        XCTAssertTrue(controller.enabled)
        XCTAssertTrue(controller.notificationsDenied)
        XCTAssertEqual(fake.calls.last, "remove")
        fake.status = .authorized
        await controller.refreshPermission(plan: try plan(), now: now)
        XCTAssertEqual(fake.calls.last, "add")
        XCTAssertFalse(controller.notificationsDenied)
    }

    func testFixtureModeMakesNoCalls() async throws {
        let controller = BedtimeReminderController(scheduler: nil, defaults: defaults)
        await controller.setEnabled(true, plan: try plan(), now: now)
        await controller.reschedule(plan: try plan(), now: now)
        await controller.refreshPermission(plan: nil, now: now)
        XCTAssertTrue(controller.enabled)
        XCTAssertFalse(controller.notificationsDenied)
    }
}

private final class FakeScheduling: NotificationScheduling, @unchecked Sendable {
    var status: UNAuthorizationStatus
    let grants: Bool
    private(set) var calls: [String] = []
    private(set) var added: [UNNotificationRequest] = []

    init(status: UNAuthorizationStatus, grants: Bool) {
        self.status = status
        self.grants = grants
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        calls.append("status")
        return status
    }
    func requestAuthorization() async -> Bool {
        calls.append("request")
        if status == .notDetermined { status = grants ? .authorized : .denied }
        return grants
    }
    func add(_ request: UNNotificationRequest) async throws {
        calls.append("add")
        added.append(request)
    }
    func removePending(identifier: String) {
        calls.append("remove")
    }
}
