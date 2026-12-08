import Foundation

public struct TrendWindow: Sendable, Equatable {
    public enum Range: String, CaseIterable, Sendable { case week = "W", month = "M", sixMonths = "6M", year = "Y"
        public var length: Int {
            switch self {
            case .week: 7
            case .month: 30
            case .sixMonths: 180
            case .year: 365
            }
        }
        /// The ranges Trends offers.
        public static let selectable: [Range] = [.week, .month, .sixMonths, .year]
    }

    /// One Monday-to-Sunday week of the window (London dates); the first and last can be partial.
    public struct Week: Sendable, Equatable {
        public var start: String
        public var end: String
        /// The same mean as the AVERAGE header over the week's rows; nil when the week has no value.
        public var mean: Double?
    }
    public var range: Range
    public var end: String
    public init(range: Range = .week, end: String) { self.range = range; self.end = end }
    public var start: String { GoopFormat.addingDays(1 - range.length, to: end) }
    /// The range label; a year carries the year on both ends (trends-year-spec.md §3.1).
    public var label: String { GoopFormat.range(from: start, to: end, bothYears: range == .year) }
    public var prior: TrendWindow { TrendWindow(range: range, end: GoopFormat.addingDays(-range.length, to: end)) }
    public func canPrevious(oldestDate: String?) -> Bool { oldestDate.map { prior.end >= $0 } ?? false }
    public func canNext(defaultDate: String) -> Bool { end < defaultDate }
    public func next(defaultDate: String) -> TrendWindow { TrendWindow(range: range, end: min(GoopFormat.addingDays(range.length, to: end), defaultDate)) }
    public func summary(rows: [DayRow], metric: TrendMetricKey, comparison: ComparisonConstants? = nil) -> (mean: Double?, available: Int, omittedOpenDay: Bool) {
        let firstDate = start
        return Self.summary(rows: rows.filter { firstDate <= $0.date && $0.date <= end }, metric: metric, comparison: comparison)
    }

    /// The window split into Monday-to-Sunday weeks, each with its `summary` mean (trends-year-spec.md §3.2).
    public func weeks(rows: [DayRow], metric: TrendMetricKey, comparison: ComparisonConstants? = nil) -> [Week] {
        let indexed = Dictionary(rows.map { ($0.date, $0) }, uniquingKeysWith: { _, latest in latest })
        let dates = GoopFormat.dates(from: start, to: end)
        guard let first = dates.first.flatMap(GoopFormat.dateValue) else { return [] }
        // Days since the Monday on or before the first date; one weekday lookup covers the whole window.
        let offset = (GoopFormat.calendar.component(.weekday, from: first) + 5) % 7
        var groups: [[String]] = []
        for (index, date) in dates.enumerated() {
            if groups.isEmpty || (offset + index) % 7 == 0 { groups.append([date]) } else { groups[groups.count - 1].append(date) }
        }
        return groups.map { dates in
            Week(start: dates[0], end: dates[dates.count - 1],
                 mean: Self.summary(rows: dates.compactMap { indexed[$0] }, metric: metric, comparison: comparison).mean)
        }
    }

    static func isMonday(_ date: String) -> Bool {
        guard let day = GoopFormat.dateValue(date) else { return false }
        return GoopFormat.calendar.component(.weekday, from: day) == 2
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
