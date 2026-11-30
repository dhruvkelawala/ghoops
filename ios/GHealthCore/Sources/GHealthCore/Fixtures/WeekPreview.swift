#if DEBUG
import Foundation

/// Debug-only week bodies the previews don't cover, built from a preview by the Mac's rules (week-review-spec.md §3.3).
public enum WeekPreview {
    /// A week with no row data at all: every value null and every day missing. Its targets are `no_data` once
    /// the week has ended and `open` while it runs.
    public static func empty(_ week: Week) -> Week {
        var week = week
        let days = week.daysCounted, status = week.complete ? "no_data" : "open"
        let keys: [WritableKeyPath<WeekMetrics, WeekMetric>] = [
            \.recovery, \.strain, \.sleepPerformance, \.asleepMinutes, \.sleepConsistency, \.hrvRmssdMs, \.nonRemHrBpm,
            \.zones13Minutes, \.zones45Minutes, \.strengthMinutes, \.steps,
        ]
        for key in keys {
            week.metrics[keyPath: key].value = nil
            week.metrics[keyPath: key].availableDays = 0
            week.metrics[keyPath: key].change = nil
        }
        week.targets.sleep = .init(status: status, minMinutes: week.targets.sleep.minMinutes, nights: week.targets.sleep.nights, metNights: 0, missingNights: days)
        week.targets.activity = .init(status: status, minutes: week.targets.activity.minutes, vigorousWeight: week.targets.activity.vigorousWeight, creditMinutes: nil, missingDays: days)
        week.targets.strength = .init(status: status, days: week.targets.strength.days, metDays: 0, missingDays: days)
        week.workouts.total = 0
        week.workouts.detectedEfforts = 0
        week.workouts.bySport = []
        return week
    }
}

#endif
