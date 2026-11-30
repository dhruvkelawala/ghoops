import Foundation
import Testing
@testable import GHealthCore

@Test func weekInProgressSaysSoFarAndCountsUp() throws {
    let week: Week = try fixture("preview/week_this.json")
    #expect(WeekText.span(week) == "Mon 9 – Sun 15 Mar · so far")
    #expect(WeekText.headline(week) == .init(number: "5", words: "days left", sub: "0 of 3 targets met so far"))
    #expect(WeekText.headlineSpoken(week) == "5 days left. 0 of 3 targets met so far.")
    #expect(WeekText.Target.allCases.map { WeekText.progress($0, in: week).value } == ["1", "2:25", "0"])
    #expect(WeekText.Target.allCases.map { WeekText.progress($0, in: week).unit } == ["of 5", "of 2:30", "of 2"])
    #expect(WeekText.Target.allCases.compactMap { WeekText.statusWord(WeekText.status($0, in: week)) } == ["SO FAR", "SO FAR", "SO FAR"])
    #expect(WeekText.Target.allCases.allSatisfy { WeekText.statusDetail($0, in: week) == nil })
    #expect(WeekText.Target.allCases.map { WeekText.fill($0, in: week) } == [.segments(total: 5, filled: 1), .fraction(145.0 / 150.0), .segments(total: 2, filled: 0)])
    #expect(WeekText.Target.allCases.map { WeekText.tileNote($0, in: week) } == ["7 h or more", "Zones 4–5 count 2 times", "Days with strength"]) // goop-lint: allow enginenumber: expected copy
    #expect(WeekText.cardSpoken(week) == "Week in review, Monday 9 to Sunday 15 March, so far. 5 days left. 0 of 3 targets met so far. Sleep, 1 of 5 nights. Zone minutes, 2 hours 25 of 2 hours 30. Strength, 0 of 2 days.")
    #expect(WeekText.tileSpoken(.activity, in: week) == "Zone minutes, 2 hours 25 of 2 hours 30, so far")
    #expect(WeekText.workouts(week) == .init(value: "3", unit: "last 1", sports: "Boxing 1 · Kickboxing 1 · Walking 1"))
    #expect(WeekText.stripTitle(week) == "VS SAME DAYS LAST WEEK")
    let strip = WeekText.strip(week)
    #expect(strip.map(\.label) == ["RECOVERY", "DAY STRAIN", "SLEEP", "HRV", "HOURS", "STEPS"])
    #expect(strip.map(\.value) == ["75%", "12.2", "93%", "58", "7:01", "18,777"])
    #expect(strip.map(\.compared) == ["56%", "8.2", "90%", "52", "7:02", "22,595"])
    #expect(strip.map(\.direction) == [.up, .up, .up, .up, .down, .down])
    #expect(strip[3].unit == "ms")
    #expect(strip[0].name == "Recovery" && strip[0].comparedNote == "Same days last week 56%")
    #expect(strip[3].comparedNote == "Same days last week 52 ms")
    #expect(WeekText.stripNote(week) == nil)
}

@Test func finishedWeekNamesEachStatusAndTheMissingNight() throws {
    let week: Week = try fixture("preview/week_last.json")
    #expect(WeekText.span(week) == "Mon 2 – Sun 8 Mar")
    #expect(WeekText.headline(week) == .init(number: "1", words: "of 3 targets met", sub: nil))
    #expect(WeekText.Target.allCases.compactMap { WeekText.statusWord(WeekText.status($0, in: week)) } == ["NO DATA", "MET", "NOT MET"])
    #expect(WeekText.statusDetail(.sleep, in: week) == "· 1 night missing")
    #expect(WeekText.statusDetail(.activity, in: week) == nil)
    #expect(WeekText.progress(.activity, in: week).value == "3:42")
    #expect(WeekText.Target.allCases.map { WeekText.fill($0, in: week) } == [.segments(total: 5, filled: 4), .fraction(1), .segments(total: 2, filled: 0)])
    #expect(WeekText.tileSpoken(.sleep, in: week) == "Sleep, 4 of 5 nights of 7 h or more, no data, 1 night missing")
    #expect(WeekText.workouts(week) == .init(value: "4", unit: "last 5", sports: "Kickboxing 2 · Boxing 1 · Walking 1"))
    #expect(WeekText.stripTitle(week) == "VS WEEK BEFORE")
    let strip = WeekText.strip(week)
    #expect(strip.map(\.value) == ["57%", "7.8", "92%", "51", "7:12", "73,055"])
    #expect(strip.map(\.compared) == ["59%", "8.2", "92%", "52", "7:13", "68,332"])
    #expect(strip.map(\.direction) == [.down, .down, .equal, .down, .down, .up])
    #expect(strip[2].comparedNote == "Week before 92%")
    #expect(WeekText.stripNote(week) == "Averages leave out 1 missing night.")
}

@Test func targetWordsComeFromTheMacsNumbers() throws {
    var week: Week = try fixture("week_full.json")
    #expect(WeekText.tileNote(.sleep, in: week) == "7 h or more")
    #expect(WeekText.activityRule(week) == "Zones 4–5 count 2 times") // goop-lint: allow enginenumber: expected copy
    week.targets.sleep.minMinutes = 450
    week.targets.activity.vigorousWeight = 3
    week.targets.sleep.nights = 6
    week.targets.sleep.metNights = 7
    week.targets.strength.days = 3
    #expect(WeekText.tileNote(.sleep, in: week) == "7 h 30 min or more")
    #expect(WeekText.activityRule(week) == "Zones 4–5 count 3 times") // goop-lint: allow enginenumber: expected copy
    #expect(WeekText.progress(.sleep, in: week).unit == "of 6")
    #expect(WeekText.fill(.sleep, in: week) == .segments(total: 6, filled: 6))
    #expect(WeekText.fill(.strength, in: week) == .segments(total: 3, filled: week.targets.strength.metDays))
    #expect(WeekText.statusDetail(.activity, in: week) == "· 6 days missing")
    #expect(WeekText.statusWord("future_status") == nil)
}

@Test func weekWithoutZonesShowsADash() throws {
    var week: Week = try fixture("preview/week_this.json")
    week.targets.activity.creditMinutes = nil
    #expect(WeekText.progress(.activity, in: week).value == "—")
    #expect(WeekText.fill(.activity, in: week) == .fraction(0))
    #expect(WeekText.cardSpoken(week).contains("Zone minutes, no data of 2 hours 30"))
}

@Test func weekWithNoDataSaysSoEverywhere() throws {
    let week = WeekPreview.empty(try fixture("preview/week_last.json"))
    #expect(WeekText.headline(week) == .init(number: nil, words: "No data this week", sub: nil))
    #expect(WeekText.Target.allCases.compactMap { WeekText.statusWord(WeekText.status($0, in: week)) } == ["NO DATA", "NO DATA", "NO DATA"])
    #expect(WeekText.statusDetail(.sleep, in: week) == "· 7 nights missing")
    #expect(WeekText.Target.allCases.map { WeekText.progress($0, in: week).value } == ["0", "—", "0"])
    #expect(WeekText.Target.allCases.map { WeekText.fill($0, in: week) } == [.segments(total: 5, filled: 0), .fraction(0), .segments(total: 2, filled: 0)])
    #expect(WeekText.strip(week).allSatisfy { $0.value == "—" && $0.direction == nil && $0.compared != nil })
    #expect(WeekText.stripNote(week) == "No nights or days recorded this week.")
    #expect(WeekText.workouts(week).sports == "No workouts")
}

@Test func headlineCountsDaysLeftAndMetTargetsFromTheBody() throws {
    var week: Week = try fixture("preview/week_this.json")
    week.to = "2026-03-14"
    week.targets.activity.status = "met"
    #expect(WeekText.headline(week) == .init(number: "1", words: "day left", sub: "1 of 3 targets met so far"))
    week.targets.sleep.status = "no_data"
    week.targets.activity.status = "no_data"
    week.targets.strength.status = "no_data"
    #expect(WeekText.headline(week).words == "No data this week")
}

@Test func stripNamesMissingNightsAndDaysTogether() throws {
    var week: Week = try fixture("preview/week_last.json")
    week.metrics.steps.availableDays = 5
    #expect(WeekText.stripNote(week) == "Averages leave out 1 missing night and 2 missing days.")
}

@Test func openWeekSaysLastDayOnSunday() throws {
    var week: Week = try fixture("preview/week_this.json")
    week.to = week.weekEnd
    #expect(WeekText.headline(week) == .init(number: nil, words: "Last day", sub: "0 of 3 targets met so far"))
    #expect(WeekText.headlineSpoken(week) == "Last day. 0 of 3 targets met so far.")
    week.complete = true
    #expect(WeekText.headline(week) == .init(number: "0", words: "of 3 targets met", sub: nil))
}
