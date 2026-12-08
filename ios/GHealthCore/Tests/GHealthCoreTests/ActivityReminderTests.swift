import Foundation
import Testing
@testable import GHealthCore

private let start = Date(timeIntervalSince1970: 1_800_000_000)

@Test func activityReminderMeasuresNoHeartRateFromTheStartOrLastReading() {
    var session = ActivitySession(sport: .sport("BOXING"), now: start)
    #expect(ActivityReminder.plan(for: session, at: start)?.fireAt == start.addingTimeInterval(1800))

    let reading = start.addingTimeInterval(30)
    session.append(.init(t: reading, bpm: 140))
    #expect(ActivityReminder.plan(for: session, at: reading.addingTimeInterval(9)) == nil)
    let stale = ActivityReminder.plan(for: session, at: reading.addingTimeInterval(10))
    #expect(stale?.cause == .noHeartRate)
    #expect(stale?.fireAt == reading.addingTimeInterval(1800))
    #expect(stale?.body == "Boxing has had no heart rate for 30 minutes. Open ghoops to end it or carry on.")
    #expect(ActivityReminder.plan(for: session, at: reading.addingTimeInterval(100)) == stale)
}

@Test func activityReminderCancelsWhenHeartRateReturnsAndCanRearmAfterAnotherLoss() throws {
    var session = ActivitySession(sport: .sport("BOXING"), now: start)
    var schedule = ActivityReminder.Schedule()
    let initial = try #require(schedule.update(for: .init(session: session, at: start), at: start).schedule)
    schedule.didSchedule(initial, fireAt: initial.fireAt)

    let reading = start.addingTimeInterval(30)
    session.append(.init(t: reading, bpm: 140))
    let recovery = schedule.update(for: .init(session: session, at: reading), at: reading)
    #expect(recovery.cancel == initial)
    #expect(recovery.schedule == nil)

    for offset in 1...20 {
        let next = reading.addingTimeInterval(Double(offset))
        session.append(.init(t: next, bpm: 142))
        let change = schedule.update(for: .init(session: session, at: next), at: next)
        #expect(change.cancel == nil && change.schedule == nil)
    }
    let lost = reading.addingTimeInterval(30)
    let rearmed = try #require(schedule.update(for: .init(session: session, at: lost), at: lost).schedule)
    #expect(rearmed.cause == .noHeartRate)
    #expect(rearmed.fireAt == reading.addingTimeInterval(20 + 1800))
}

@Test func activityReminderSwitchesOnPauseAndResumeAndCancelsOnEndOrDiscard() throws {
    var session = ActivitySession(sport: .sport("BOXING"), now: start)
    var schedule = ActivityReminder.Schedule()
    let noHR = try #require(schedule.update(for: .init(session: session, at: start), at: start).schedule)
    schedule.didSchedule(noHR, fireAt: noHR.fireAt)

    let pausedAt = start.addingTimeInterval(60)
    session.pause(at: pausedAt)
    let pauseChange = schedule.update(for: .init(session: session, at: pausedAt), at: pausedAt)
    #expect(pauseChange.cancel == noHR)
    let pause = try #require(pauseChange.schedule)
    #expect(pause.cause == .paused)
    #expect(pause.fireAt == pausedAt.addingTimeInterval(1800))
    #expect(pause.body == "Boxing has been paused for 30 minutes. Open ghoops to end it or carry on.")
    schedule.didSchedule(pause, fireAt: pause.fireAt)

    let reading = pausedAt.addingTimeInterval(10)
    session.append(.init(t: reading, bpm: 140))
    let whilePaused = schedule.update(for: .init(session: session, at: reading), at: reading)
    #expect(whilePaused.cancel == nil && whilePaused.schedule == nil)

    let resumed = pausedAt.addingTimeInterval(30)
    session.resume(at: resumed)
    let resumeChange = schedule.update(for: .init(session: session, at: resumed), at: resumed)
    #expect(resumeChange.cancel == pause)
    let running = try #require(resumeChange.schedule)
    #expect(running.cause == .noHeartRate)
    #expect(running.fireAt == resumed.addingTimeInterval(1800))
    schedule.didSchedule(running, fireAt: running.fireAt)

    let ended = resumed.addingTimeInterval(60)
    session.finish(at: ended)
    var discardedSchedule = schedule
    let end = schedule.update(for: .init(session: session, at: ended), at: ended)
    let discard = discardedSchedule.update(for: .init(session: nil, at: ended), at: ended)
    #expect(end.cancel == running && end.schedule == nil)
    #expect(discard.cancel == running && discard.schedule == nil)
}

@Test func activityReminderAllowsEachCauseOnceAcrossARelaunch() throws {
    var session = ActivitySession(sport: .sport("BOXING"), now: start)
    var schedule = ActivityReminder.Schedule()
    let initial = try #require(schedule.update(for: .init(session: session, at: start), at: start).schedule)
    schedule.didSchedule(initial, fireAt: initial.fireAt)

    let encoded = try JSONEncoder().encode(schedule)
    schedule = try JSONDecoder().decode(ActivityReminder.Schedule.self, from: encoded)
    let relaunched = start.addingTimeInterval(1000)
    let restored = schedule.update(for: .init(session: session, at: relaunched), at: relaunched)
    #expect(restored.cancel == nil && restored.schedule == nil)

    let reading = start.addingTimeInterval(1801)
    session.append(.init(t: reading, bpm: 140))
    _ = schedule.update(for: .init(session: session, at: reading), at: reading)
    schedule = try JSONDecoder().decode(ActivityReminder.Schedule.self, from: JSONEncoder().encode(schedule))
    let lost = reading.addingTimeInterval(20)
    #expect(schedule.update(for: .init(session: session, at: lost), at: lost).schedule == nil)

    session.pause(at: lost)
    let pause = try #require(schedule.update(for: .init(session: session, at: lost), at: lost).schedule)
    schedule.didSchedule(pause, fireAt: pause.fireAt)
    let resumed = lost.addingTimeInterval(1801)
    session.resume(at: resumed)
    #expect(schedule.update(for: .init(session: session, at: resumed), at: resumed).schedule == nil)
    session.pause(at: resumed)
    #expect(schedule.update(for: .init(session: session, at: resumed), at: resumed).schedule == nil)

    let next = ActivitySession(sport: .sport("BOXING"), now: resumed)
    #expect(schedule.update(for: .init(session: next, at: resumed), at: resumed).schedule?.cause == .noHeartRate)
}

@Test func liveActivitySlowsOnlyWhenPausedAndInactive() {
    for (paused, active, interval) in [(false, true, 2.0), (false, false, 2.0), (true, true, 2.0), (true, false, 15.0)] {
        #expect(!LiveActivityCadence.shouldUpdate(after: interval - 0.1, paused: paused, appActive: active, changed: true, targetReached: false))
        #expect(LiveActivityCadence.shouldUpdate(after: interval, paused: paused, appActive: active, changed: true, targetReached: false))
    }
    #expect(!LiveActivityCadence.shouldUpdate(after: 15, paused: true, appActive: false, changed: false, targetReached: false))
    #expect(LiveActivityCadence.shouldUpdate(after: 0, paused: true, appActive: false, changed: false, targetReached: true))
}
