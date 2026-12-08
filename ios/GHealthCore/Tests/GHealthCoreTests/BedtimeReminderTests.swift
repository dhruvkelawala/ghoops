import Foundation
import Testing
@testable import GHealthCore

private func instant(_ text: String) throws -> Date {
    try #require(ISO8601DateFormatter().date(from: text))
}

private func dayFullPlan() throws -> SleepPlan {
    let day: Day = try fixture("day_full.json")
    return try #require(day.sleepPlan)
}

private struct GoalVectors: Decodable {
    struct Case: Decodable { let name: String; let expected: [SleepGoal] }
    let goals: [Case]
}

@Test func bedtimeReminderSchedulesThirtyMinutesBeforeTheFullGoal() throws {
    let plan = try dayFullPlan()
    let bedtime = try instant("2026-03-10T22:24:00Z")
    #expect(plan.goals.first { $0.pct == 100 }?.bedtime == bedtime)
    let decision = BedtimeReminder.decision(plan: plan, now: try instant("2026-03-10T12:00:00Z"))
    #expect(decision == .schedule(fire: bedtime.addingTimeInterval(-30 * 60)))
}

@Test func bedtimeReminderPassesAtAndAfterTheFireTime() throws {
    let plan = try dayFullPlan()
    let fire = try instant("2026-03-10T21:54:00Z")
    #expect(BedtimeReminder.decision(plan: plan, now: fire) == .none(.passed))
    #expect(BedtimeReminder.decision(plan: plan, now: fire.addingTimeInterval(1)) == .none(.passed))
    #expect(BedtimeReminder.decision(plan: plan, now: fire.addingTimeInterval(-1)) == .schedule(fire: fire))
}

@Test func bedtimeReminderNeedsAnOkPlanWithAFullGoal() throws {
    let now = try instant("2026-03-10T12:00:00Z")
    var plan = try dayFullPlan()
    #expect(BedtimeReminder.decision(plan: nil, now: now) == .none(.noPlan))
    var unavailable = plan
    unavailable.status = .unavailable
    #expect(BedtimeReminder.decision(plan: unavailable, now: now) == .none(.noPlan))
    var empty = plan
    empty.goals = []
    #expect(BedtimeReminder.decision(plan: empty, now: now) == .none(.noPlan))
    plan.goals.removeAll { $0.pct == 100 }
    #expect(plan.goals.contains { $0.pct == 85 })
    #expect(BedtimeReminder.decision(plan: plan, now: now) == .none(.noPlan))
}

@Test func bedtimeReminderIgnoresAPlanMoreThanADayAhead() throws {
    let plan = try dayFullPlan()
    let bedtime = try instant("2026-03-10T22:24:00Z")
    #expect(BedtimeReminder.decision(plan: plan, now: bedtime.addingTimeInterval(-25 * 3600)) == .none(.noPlan))
}

@Test func bedtimeReminderFiresExactlyThirtyMinutesBeforeTheInstantAcrossTheClockChange() throws {
    let vectors: GoalVectors = try fixture("scores/sleep_plan.json")
    let goals = try #require(vectors.goals.first { $0.name == "spring_forward" }?.expected)
    let zero = try #require(vectors.goals.first { $0.name == "zero_efficiency" }?.expected)
    var plan = try dayFullPlan()
    plan.goals = goals
    let bedtime = try #require(goals.first { $0.pct == 100 }?.bedtime)
    let decision = BedtimeReminder.decision(plan: plan, now: bedtime.addingTimeInterval(-6 * 3600))
    guard case .schedule(let fire) = decision else { Issue.record("expected a reminder, got \(decision)"); return }
    #expect(bedtime.timeIntervalSince(fire) == 30 * 60)
    plan.goals = zero
    #expect(BedtimeReminder.decision(plan: plan, now: bedtime.addingTimeInterval(-6 * 3600)) == .none(.noPlan))
}

@Test func bedtimeReminderCopyCarriesNoValueInTheNotification() throws {
    #expect(BedtimeReminderText.title == "Bedtime soon")
    #expect(BedtimeReminderText.body == "Your suggested bedtime is in 30 minutes.")
    let named = HostName("studio")
    let fire = try instant("2026-03-10T21:49:00Z")
    #expect(BedtimeReminderText.caption(enabled: false, notificationsDenied: false, decision: .schedule(fire: fire), host: named)
        == "A notification 30 minutes before tonight's suggested bedtime.")
    #expect(BedtimeReminderText.caption(enabled: true, notificationsDenied: false, decision: .schedule(fire: fire), host: named)
        == "Tonight's reminder is at 21:49.")
    #expect(BedtimeReminderText.caption(enabled: true, notificationsDenied: false, decision: .none(.noPlan), host: named)
        == "No reminder yet. It needs tonight's sleep plan from studio.")
    #expect(BedtimeReminderText.caption(enabled: true, notificationsDenied: false, decision: .none(.noPlan), host: .unknown)
        == "No reminder yet. It needs tonight's sleep plan from your ghoops host.")
    #expect(BedtimeReminderText.caption(enabled: true, notificationsDenied: false, decision: .none(.passed), host: .unknown)
        == "No reminder tonight. The time has passed.")
    #expect(BedtimeReminderText.caption(enabled: true, notificationsDenied: true, decision: .schedule(fire: fire), host: named)
        == "Notifications for ghoops are off in iOS Settings.")
    #expect(BedtimeReminderText.caption(enabled: false, notificationsDenied: true, decision: .none(.noPlan), host: .unknown)
        == "Notifications for ghoops are off in iOS Settings.")
}
