import Foundation
import Observation
import UserNotifications
import GHealthCore

/// The parts of `UNUserNotificationCenter` the bedtime reminder uses, so tests can record calls (bedtime-reminder-spec.md §9).
protocol NotificationScheduling: Sendable {
    func authorizationStatus() async -> UNAuthorizationStatus
    func requestAuthorization() async -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePending(identifier: String)
}

extension UNAuthorizationStatus {
    var permitsNotifications: Bool { [.authorized, .provisional, .ephemeral].contains(self) }
}

struct LiveNotificationScheduling: NotificationScheduling {
    func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
    func requestAuthorization() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
    }
    func add(_ request: UNNotificationRequest) async throws {
        try await UNUserNotificationCenter.current().add(request)
    }
    func removePending(identifier: String) {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}

/// Keeps the one bedtime notification in step with the switch, the permission and the latest sleep plan.
@MainActor @Observable
final class BedtimeReminderController {
    private let scheduler: NotificationScheduling?
    private let defaults: UserDefaults
    /// The stored choice. It stays on while iOS has notifications off, so the reminder returns when they are allowed again.
    private(set) var enabled: Bool
    private(set) var authorization: UNAuthorizationStatus = .notDetermined
    /// The owner turned the switch on and iOS refused.
    private(set) var refused = false

    /// `scheduler` is nil in fixture mode, which never touches real notifications.
    init(scheduler: NotificationScheduling?, defaults: UserDefaults = .standard) {
        self.scheduler = scheduler
        self.defaults = defaults
        enabled = defaults.bool(forKey: BedtimeReminder.enabledKey)
    }

    /// Notifications for ghoops are off in iOS Settings and the owner wants the reminder.
    var notificationsDenied: Bool { authorization == .denied && (enabled || refused) }

    func setEnabled(_ on: Bool, plan: SleepPlan?, now: Date) async {
        refused = false
        guard on else {
            store(false)
            scheduler?.removePending(identifier: BedtimeReminder.identifier)
            return
        }
        guard let scheduler else { store(true); return }
        authorization = await scheduler.authorizationStatus()
        if authorization == .notDetermined {
            _ = await scheduler.requestAuthorization()
            authorization = await scheduler.authorizationStatus()
        }
        guard authorization.permitsNotifications else {
            refused = true
            store(false)
            scheduler.removePending(identifier: BedtimeReminder.identifier)
            return
        }
        store(true)
        await reschedule(plan: plan, now: now)
    }

    /// Reads the permission again, as when the app comes to the foreground.
    func refreshPermission(plan: SleepPlan?, now: Date) async {
        guard let scheduler else { return }
        authorization = await scheduler.authorizationStatus()
        await reschedule(plan: plan, now: now)
    }

    /// Replaces or removes the pending request from the latest plan the phone holds.
    func reschedule(plan: SleepPlan?, now: Date) async {
        guard let scheduler else { return }
        guard enabled, authorization.permitsNotifications, case .schedule(let fire) = BedtimeReminder.decision(plan: plan, now: now) else {
            scheduler.removePending(identifier: BedtimeReminder.identifier)
            return
        }
        let content = UNMutableNotificationContent()
        content.title = BedtimeReminderText.title
        content.body = BedtimeReminderText.body
        content.sound = .default
        content.interruptionLevel = .active
        content.threadIdentifier = "bedtime"
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: fire.timeIntervalSince(now), repeats: false)
        try? await scheduler.add(UNNotificationRequest(identifier: BedtimeReminder.identifier, content: content, trigger: trigger))
    }

    private func store(_ value: Bool) {
        enabled = value
        defaults.set(value, forKey: BedtimeReminder.enabledKey)
    }
}
