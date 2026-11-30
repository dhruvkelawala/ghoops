import Foundation
import Testing
@testable import GHealthCore

@Test func optionalPresentationFieldsDecodeFromMacBodies() throws {
    let snapshot: Snapshot = try fixture("snapshot.json")
    let sleep: Sleep = try fixture("sleep_full.json")
    let day: Day = try fixture("day_full.json")
    for summary in [snapshot.day.sleep.sleepingHr, snapshot.sleep.sleepingHr, day.sleep.sleepingHr, sleep.sleepingHr] {
        let detail = try #require(summary)
        #expect(detail.status == .ok && detail.meanBpm == 52)
        #expect(detail.lowestAt != nil && detail.lowestBpm == 49 && detail.asleepAfterLowestMinutes == 344)
        #expect(detail.restingHrBpm == 56 && detail.belowRestingPct == 100)
        #expect(detail.daytimeMeanBpm == 75 && detail.dropFromDaytimePct == 30)
        #expect(detail.asleepCoveredMinutes == 415 && detail.daytimeCoveredMinutes == 866)
    }
    #expect(sleep.hrvDetail?.averageMs == day.vitals.metrics.hrvRmssd.value)
    #expect(sleep.hrvDetail?.deepSleepMs == 63 && day.sleep.hrvDetail?.entropy == 2.9)
    #expect(day.vitals.metrics.spo2.nightLow == 94.9 && day.vitals.metrics.spo2.nightHigh == 97.8)
    let hrv = day.comparison?.metrics["hrv_rmssd_ms"]
    #expect(hrv?.steady == 0.05 && hrv?.scale == "ratio")

    let days: Days = try fixture("days_full.json")
    #expect(days.days.last?.recoveryCalibrating == false && days.days.last?.strainConfidence == .high)
    let constants = try #require(day.scoreConstants)
    #expect(constants.sleep.sleepingHr?.minAsleepMinutes == 180 && constants.sleep.sleepingHr?.minDaytimeMinutes == 360)
    #expect(constants.comparison?.steadySd == 0.5)
    #expect(constants.workouts.comparisonDays == 90 && constants.workouts.comparisonMin == 3)
    #expect(constants.journal?.minAnswers == 10 && constants.journal?.seFactor == 2)

    let journal: Journal = try fixture("journal/journal_basic.json")
    #expect(journal.impact?.behaviours.first?.yesMornings == 10)
    #expect(journal.impact?.behaviours.first?.status == "ok")
    #expect(journal.impact?.behaviours.first?.se != nil)
    #expect(journal.impact?.behaviours.last?.status == "insufficient")
    #expect(journal.impact?.behaviours.last?.se == nil)
    let impact = try JSONCoding.decoder().decode(JournalImpactBehaviour.self, from: Data("""
        {"key":"alcohol","status":"unclear","yes_mornings":11,"no_mornings":13,"yes_mean":71,"no_mean":70,"difference":1,"se":4.3,"direction":null}
        """.utf8))
    #expect(impact.status == "unclear" && impact.se == 4.3 && impact.direction == nil)
}

@Test func olderMacBodiesDecodeWithoutNewPresentationFields() throws {
    let snapshot: Snapshot = try fixture("preview/snapshot_fresh.json")
    #expect(snapshot.sleep.sleepingHr == nil && snapshot.day.sleep.sleepingHr == nil)
    #expect(snapshot.sleep.hrvDetail == nil && snapshot.day.sleep.hrvDetail == nil)
    #expect(snapshot.day.vitals.metrics.spo2.nightLow == nil && snapshot.day.vitals.metrics.spo2.nightHigh == nil)
    #expect(snapshot.day.comparison?.metrics["hrv_rmssd_ms"]?.steady == nil)
    #expect(snapshot.days.days.last?.recoveryCalibrating == nil && snapshot.days.days.last?.strainConfidence == nil)
    #expect(snapshot.day.scoreConstants?.comparison == nil && snapshot.day.scoreConstants?.sleep.sleepingHr == nil)
    #expect(snapshot.day.scoreConstants?.workouts.comparisonMin == nil)
    #expect(!snapshot.day.workouts.isEmpty && snapshot.day.workouts.allSatisfy { $0.comparison == nil })
}

@Test func steadyDirectionsUseTheSuppliedScaleAndBand() {
    #expect(Steady.direction(value: 96.5, reference: 96.4, steady: 0.1, scale: "linear") == .equal)
    #expect(Steady.direction(value: 96.6, reference: 96.4, steady: 0.1, scale: "linear") == .up)
    #expect(Steady.direction(value: 96.2, reference: 96.4, steady: 0.1, scale: "linear") == .down)
    #expect(Steady.direction(value: 66, reference: 60, steady: 0.1, scale: "ratio") == .equal)
    #expect(Steady.direction(value: 67, reference: 60, steady: 0.1, scale: "ratio") == .up)
    #expect(Steady.direction(value: 54, reference: 60, steady: 0.1, scale: "ratio") == .down)
    #expect(Steady.direction(value: 100, reference: 50, steady: log(2.0), scale: "ratio") == .equal)
    #expect(Steady.direction(value: 0, reference: 60, steady: 0.1, scale: "ratio") == nil)
    #expect(Steady.direction(value: 67, reference: 60, steady: nil, scale: "linear") == nil)
    #expect(Steady.direction(value: 67, reference: 60, steady: 0.1, scale: nil) == nil)
}

@Test func honestTrendSummaryOmitsOpenAccumulatingValuesAndUsesGeometricHRV() throws {
    let days: Days = try fixture("days_full.json")
    var open = try #require(days.days.last)
    open.date = "2026-03-10"
    open.cycleStatus = "open"
    open.hrvRmssdMs = 100
    open.strain = 0
    open.zones13Minutes = 0
    open.zones45Minutes = 0
    open.strengthMinutes = 0
    open.steps = 0
    open.recoveryCalibrating = nil
    open.strainConfidence = nil
    var closed = open
    closed.date = "2026-03-09"
    closed.cycleStatus = "closed"
    closed.hrvRmssdMs = 25
    closed.strain = 10
    closed.zones13Minutes = 20
    closed.zones45Minutes = 30
    closed.strengthMinutes = 40
    closed.steps = 100
    var invalidHRV = closed
    invalidHRV.date = "2026-03-08"
    invalidHRV.hrvRmssdMs = 0

    let window = TrendWindow(end: open.date)
    let comparison = ComparisonConstants(steadySd: 0.5)
    for (metric, final) in [(TrendMetricKey.strain, 10.0), (.zones13, 20), (.zones45, 30), (.strength, 40), (.steps, 100)] {
        let legacy = window.summary(rows: [open, closed], metric: metric)
        #expect(legacy.mean == final / 2 && legacy.available == 2 && !legacy.omittedOpenDay)
        let current = window.summary(rows: [open, closed], metric: metric, comparison: comparison)
        #expect(current.mean == final && current.available == 1 && current.omittedOpenDay)
    }
    let honestHRV = window.summary(rows: [open, closed, invalidHRV], metric: .hrv, comparison: comparison)
    #expect(honestHRV.mean == 50 && honestHRV.available == 2 && !honestHRV.omittedOpenDay)
    #expect(window.summary(rows: [open, closed], metric: .hrv).mean == 63)
}

@Test func honestTrendCopyUsesTheWeeklyVerdictOrThePriorWindow() {
    let comparison = ComparisonConstants(steadySd: 0.5)
    let plain = "Your average blood oxygen over these 11 days was 96.4%."
    let sentences: [(ComparisonDirection?, String)] = [
        (.up, " That's higher than the 11 days before."),
        (.down, " That's lower than the 11 days before."),
        (.equal, " That's about the same as the 11 days before."),
        (nil, "")
    ]
    for (direction, suffix) in sentences {
        #expect(Insights.trend(metric: .spo2, length: 11, available: 11, average: 96.4, range: 95...96,
                               comparison: comparison, priorDirection: direction) == plain + suffix)
    }
    #expect(Insights.trend(metric: .spo2, length: 11, available: 11, average: 96.4, range: 95...96) == "Your average blood oxygen over these 11 days was above its typical range (95% - 96%).")
    #expect(TrendMetricKey.spo2.display(96.4) == "96.4%")
    let week = Insights.hrvWeek(position: "below", days: 9)
    #expect(Insights.trend(metric: .hrv, length: 7, available: 7, average: 55, week: week,
                           comparison: comparison, priorDirection: .up) == "Your 9-day HRV average is below your usual range.")
    #expect(Insights.trend(metric: .strain, length: 7, available: 6, average: 11.3, comparison: comparison,
                           omittedOpenDay: true) == "Your average day strain over these 7 days was 11.3. Today is still in progress and isn't in the average.")
}
