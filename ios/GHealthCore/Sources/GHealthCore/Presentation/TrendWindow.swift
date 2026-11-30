import Foundation

public struct TrendWindow: Sendable, Equatable {
    public enum Range: String, CaseIterable, Sendable { case week = "W", month = "M", sixMonths = "6M"
        public var length: Int { self == .week ? 7 : self == .month ? 30 : 180 }
    }
    public var range: Range
    public var end: String
    public init(range: Range = .week, end: String) { self.range = range; self.end = end }
    public var start: String { GoopFormat.addingDays(1 - range.length, to: end) }
    public var prior: TrendWindow { TrendWindow(range: range, end: GoopFormat.addingDays(-range.length, to: end)) }
    public func canPrevious(oldestDate: String?) -> Bool { oldestDate.map { prior.end >= $0 } ?? false }
    public func canNext(defaultDate: String) -> Bool { end < defaultDate }
    public func next(defaultDate: String) -> TrendWindow { TrendWindow(range: range, end: min(GoopFormat.addingDays(range.length, to: end), defaultDate)) }
    public func summary(rows: [DayRow], metric: TrendMetricKey, comparison: ComparisonConstants? = nil) -> (mean: Double?, available: Int, omittedOpenDay: Bool) {
        let firstDate = start
        return Self.summary(rows: rows.filter { firstDate <= $0.date && $0.date <= end }, metric: metric, comparison: comparison)
    }

    public static func summary(rows: [DayRow], metric: TrendMetricKey, comparison: ComparisonConstants? = nil) -> (mean: Double?, available: Int, omittedOpenDay: Bool) {
        let geometric = comparison != nil && metric == .hrv
        let accumulates = metric.group == .strain
        var omittedOpenDay = false
        var values: [Double] = []
        for row in rows {
            guard let value = metric.value(row) else { continue }
            if accumulates && row.cycleStatus == "open" && (comparison != nil || row.hasFinalityFields) {
                omittedOpenDay = true
            } else if !geometric || value > 0 {
                values.append(value)
            }
        }
        guard !values.isEmpty else { return (nil, 0, omittedOpenDay) }
        let sum = geometric ? values.reduce(0) { $0 + log($1) } : values.reduce(0, +)
        let mean = sum / Double(values.count)
        return (GoopFormat.rounded(geometric ? exp(mean) : mean, decimals: metric.decimals(comparison: comparison)),
                values.count, omittedOpenDay)
    }
}
