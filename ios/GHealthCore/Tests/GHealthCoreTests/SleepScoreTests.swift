import Testing
@testable import GHealthCore

@Test func sleepBodiesKeepPerformanceAndSufficiencyDistinct() throws {
    let day: Day = try fixture("day_full.json")
    let sleep: Sleep = try fixture("sleep_full.json")
    let snapshot: Snapshot = try fixture("snapshot.json")
    let days: Days = try fixture("days_full.json")
    let version = try #require(day.scoreVersion)
    #expect(version == sleep.scoreVersion && version == snapshot.scoreVersion && version == days.scoreVersion)
    #expect(sleep.performance.parts?.efficiency == 100)
    #expect(snapshot.day.sleep.performance.value == 95)
    #expect(snapshot.sleep.performance.value == 95)
    #expect(snapshot.day.sleep.consistency.sri == 93.8)
    #expect(snapshot.sleep.consistency.pairsUsed == 3)
    #expect(snapshot.sleep.scoreConstants?.sleep.consistency?.days == 4)
    #expect(snapshot.sleep.scoreConstants?.sleep.consistency?.minPairs == 2)
    #expect(snapshot.sleep.scoreConstants?.sleep.composite?.weights.efficiency == 0.15)
    #expect(snapshot.sleep.scoreConstants?.sleep.composite?.efficiencyFullPct == 90)
    #expect(day.comparison?.metrics["sleep_performance"]?.mean == 94.8)
    let row = try #require(days.days.first)
    #expect(row.sleepPerformance == 99)
    #expect(row.sleepSufficiency == 99)
    let empty = try #require(days.days.first { $0.date == "2026-03-05" })
    #expect(empty.sleepPerformance == nil && empty.sleepSufficiency == nil)
}

@Test func sleepBodiesDecodeDebtAndItsConstants() throws {
    let snapshot: Snapshot = try fixture("snapshot.json")
    #expect(snapshot.day.sleep.need.debtMinutes == 63)
    #expect(snapshot.sleep.need.debtMinutes == 63)
    #expect(snapshot.sleep.need.debtExtraMinutes == 16)
    let debt = try #require(snapshot.sleep.scoreConstants?.sleep.debt)
    #expect(debt.nights == 3)
    #expect(debt.factor == 0.25)
    #expect(debt.repayFactor == 0.5)
    #expect(debt.maxMinutes == 60)
}

@Test func pendingSleepHasNoPerformanceOrSufficiencyValue() throws {
    let pending = try compositeNight("no_sleep_today")
    #expect(pending.performance.value == nil && pending.sufficiency.value == nil)
    #expect(pending.performance.status == .pending && pending.performance.reason == .noSleep)
}

@Test(arguments: [
    (false, false, ""),
    (true, false, " Changes in when you slept and woke lowered it."),
    (false, true, " Time awake in bed lowered it."),
    (true, true, " Changes in when you slept and woke, plus time awake in bed, lowered it.")
])
func compositeInsightUsesEachReportedBand(consistencyLow: Bool, efficiencyLow: Bool, ending: String) throws {
    var sleep = try compositeNight("odd_time_poor_efficiency")
    sleep.asleepMinutes = 444
    sleep.need.totalMinutes = 472
    sleep.need.debtExtraMinutes = 0
    sleep.need.strainExtraMinutes = 0
    sleep.consistency.band = consistencyLow ? .low : .medium
    sleep.efficiencyBand = efficiencyLow ? .low : .medium
    let intro = "Your Sleep Performance is sufficient. "
    #expect(Insights.sleep(sleep) == intro + "You got 7:24 of the 7:52 you needed." + ending)
    sleep.sufficiency.band = .medium
    #expect(Insights.sleep(sleep) == intro + "You were 0:28 short of the 7:52 you needed." + ending)
}

@Test func compositeBreakdownShowsTheNightsSharesAndReportedTotal() throws {
    var sleep = try compositeNight("odd_time_poor_efficiency")
    let breakdown = SleepScore.breakdown(sleep)
    #expect(breakdown.lines.map(\.label) == ["Hours vs. needed", "Consistency", "Efficiency"])
    #expect(breakdown.lines.map(\.note) == ["94% · 70% weight", "52% · 15% weight", "84% · scores 70 · 15% weight"])
    #expect(breakdown.lines.map(\.value) == ["+65.8", "+7.8", "+10.5"])
    #expect(breakdown.total == "84%")

    sleep = try compositeNight("no_consistency")
    let partial = SleepScore.breakdown(sleep)
    #expect(partial.lines.map(\.note) == ["94% · 85% weight", "Not available · share moved to hours", "88% · scores 90 · 15% weight"])
    #expect(partial.lines.map(\.value) == ["+79.9", "—", "+13.5"])
    #expect(partial.total == "93%")

    let noSleep = try compositeNight("no_sleep")
    let empty = SleepScore.breakdown(noSleep)
    #expect(empty.lines.map(\.value) == ["—", "—", "—"] && empty.total == "—")
    let pending = SleepScore.breakdown(sleep, pending: true)
    #expect(pending.lines.map(\.value) == ["—", "—", "—"] && pending.total == "—")
}

@Test func compositeBreakdownUsesTheMacsRules() throws {
    var sleep = try compositeNight("odd_time_poor_efficiency")
    sleep.scoreConstants?.sleep.composite?.efficiencyZeroPct = 71
    sleep.scoreConstants?.sleep.composite?.efficiencyFullPct = 93
    let changed = SleepScore.breakdown(sleep)
    #expect(changed.rule == "Efficiency scores nothing at 71% and full marks from 93%. The total is rounded to a whole percent.")
    sleep.scoreConstants?.sleep.composite = nil
    let unknown = SleepScore.breakdown(sleep)
    #expect(unknown.rule == nil && unknown.lines.map(\.value) == ["—", "—", "—"])
    #expect(unknown.total == "84%")
}

private func compositeNight(_ name: String) throws -> Sleep {
    struct Vectors: Decodable {
        struct Night: Decodable {
            struct Input: Decodable { let efficiencyPct: Int?; let performance: Performance }
            let name: String
            let input: Input
            let expected: SleepComposite
        }
        let cases: [Night]
    }
    let vectors: Vectors = try fixture("scores/sleep_composite.json")
    let night = try #require(vectors.cases.first { $0.name == name })
    var sleep: Sleep = try fixture("sleep_full.json")
    sleep.performance = night.expected
    sleep.sufficiency = night.input.performance
    let band = sleep.scoreConstants?.sleep.performanceBands
    if let value = sleep.sufficiency.value, let band {
        sleep.sufficiency.band = value >= band.high ? .high : value >= band.medium ? .medium : .low
    }
    sleep.efficiencyPct = night.input.efficiencyPct
    return sleep
}
