import Foundation
import GHealthCore
import UserNotifications

@MainActor
final class ActivityReminderNotifications {
    private nonisolated static let thread = "workout-reminder"
    private nonisolated static let workoutIDKey = "workoutID"
    private let scheduler: any NotificationScheduling
    private let defaults: UserDefaults
    private var schedule: ActivityReminder.Schedule
    private var desired: (observation: ActivityReminder.Observation, at: Date)?
    private var reconciling = false

    nonisolated static func workoutID(for request: UNNotificationRequest) -> String? {
        guard request.content.threadIdentifier == thread else { return nil }
        return request.content.userInfo[workoutIDKey] as? String
    }

    init(scheduler: any NotificationScheduling, defaults: UserDefaults = .standard) {
        self.scheduler = scheduler
        self.defaults = defaults
        schedule = defaults.data(forKey: Self.thread)
            .flatMap { try? JSONDecoder().decode(ActivityReminder.Schedule.self, from: $0) } ?? .init()
    }

    func update(session: ActivitySession?, at now: Date) {
        let observation = ActivityReminder.Observation(session: session, at: now)
        guard observation != desired?.observation else { return }
        desired = (observation, now)
        guard !reconciling else { return }
        reconciling = true
        Task { await reconcile() }
    }

    private func reconcile() async {
        while let desired {
            let previous = schedule
            let change = schedule.update(for: desired.observation, at: desired.at)
            if let cancel = change.cancel { scheduler.removePending(identifier: identifier(for: cancel)) }
            if schedule != previous { persistSchedule() }

            if let reminder = change.schedule,
               await scheduler.authorizationStatus().permitsNotifications,
               desired.observation == self.desired?.observation {
                await add(reminder)
            }
            if desired.observation == self.desired?.observation { break }
        }
        reconciling = false
    }

    private func add(_ reminder: ActivityReminder) async {
        let content = UNMutableNotificationContent()
        content.title = "Still working out?"
        content.body = reminder.body
        content.sound = .default
        content.threadIdentifier = Self.thread
        content.userInfo = [Self.workoutIDKey: reminder.workoutID]
        let now = Date.now
        let interval = max(1, reminder.fireAt.timeIntervalSince(now))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: identifier(for: reminder), content: content, trigger: trigger)
        do {
            try await scheduler.add(request)
            schedule.didSchedule(reminder, fireAt: now.addingTimeInterval(interval))
            persistSchedule()
        } catch { return }
    }

    private func identifier(for reminder: ActivityReminder) -> String {
        "\(Self.thread).\(reminder.workoutID).\(reminder.cause.rawValue)"
    }

    private func persistSchedule() {
        defaults.set(try? JSONEncoder().encode(schedule), forKey: Self.thread)
    }
}
