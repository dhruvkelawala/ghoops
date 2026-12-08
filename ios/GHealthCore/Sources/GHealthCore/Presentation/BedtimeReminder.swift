import Foundation

/// The phone's bedtime reminder: one local notification before tonight's suggested bedtime (bedtime-reminder-spec.md).
public enum BedtimeReminder {
    /// A phone display rule, not an engine number (bedtime-reminder-spec.md §2). Copy interpolates it, so the lint has no literal to allow.
    public static let leadMinutes = 30
    /// The `UNNotificationRequest` identifier; each new decision replaces the one request.
    public static let identifier = "io.ghealth.bedtime-reminder"
    /// `Bool`, default false: the More switch `Bedtime reminder`.
    public static let enabledKey = "bedtime.reminder.enabled"

    public enum Skip: Equatable, Sendable {
        /// No plan for tonight, no 100% goal, or a plan too far ahead to be tonight's.
        case noPlan
        /// The reminder time is not after now.
        case passed
    }

    public enum Decision: Equatable, Sendable {
        case schedule(fire: Date)
        case none(Skip)
    }

    /// The suggested bedtime is always the 100% goal's, as `brief` reports; the phone never works one out itself.
    public static func decision(plan: SleepPlan?, now: Date) -> Decision {
        guard let plan, plan.status == .ok, let bedtime = plan.goals.first(where: { $0.pct == 100 })?.bedtime else { return .none(.noPlan) }
        let fire = bedtime.addingTimeInterval(-Double(leadMinutes * 60))
        guard fire > now else { return .none(.passed) }
        guard fire.timeIntervalSince(now) <= 24 * 60 * 60 else { return .none(.noPlan) }
        return .schedule(fire: fire)
    }
}

public enum BedtimeReminderText {
    public static let title = "Bedtime soon"
    /// Carries no clock time or health value, because it shows on the Lock Screen (§6).
    public static var body: String { "Your suggested bedtime is in \(BedtimeReminder.leadMinutes) minutes." }

    /// The caption under More's `BEDTIME REMINDER` row (§7).
    public static func caption(enabled: Bool, notificationsDenied: Bool, decision: BedtimeReminder.Decision, host: HostName) -> String {
        if notificationsDenied { return "Notifications for ghoops are off in iOS Settings." }
        guard enabled else { return "A notification \(BedtimeReminder.leadMinutes) minutes before tonight's suggested bedtime." }
        switch decision {
        case .schedule(let fire): return "Tonight's reminder is at \(GoopFormat.time(fire))."
        case .none(.noPlan): return "No reminder yet. It needs tonight's sleep plan from \(host.phrase)."
        case .none(.passed): return "No reminder tonight. The time has passed."
        }
    }
}
