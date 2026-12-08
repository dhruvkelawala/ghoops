import Foundation

/// Words for the Week in Review card and sheet, direction 3: headline and tiles (week-review-spec.md §9.4).
/// Every number comes from the Mac's `week` body.
public enum WeekText {
    public enum Target: String, CaseIterable, Sendable { case sleep, activity, strength }

    /// The answer line: a Sofia number, its words, and an optional line under them.
    public struct Headline: Sendable, Equatable {
        public var number: String?
        public var words: String
        public var sub: String?
    }

    /// How a tile's bar fills: one segment per night or day the target needs, or one bar for zone minutes.
    public enum Fill: Sendable, Equatable {
        case segments(total: Int, filled: Int)
        case fraction(Double)
    }

    /// One value in the VS strip: this week's value, the compared week's value under it, and the triangle.
    public struct StripItem: Sendable, Equatable {
        public var label: String
        public var name: String
        public var metric: TrendMetricKey
        public var value: String
        public var unit: String?
        public var compared: String?
        public var direction: ComparisonDirection?
        /// "Same days last week 56%": the note at accessibility sizes, and what VoiceOver reads after the value.
        public var comparedNote: String?
    }

    public struct Workouts: Sendable, Equatable {
        public var value: String
        public var unit: String
        public var sports: String
    }

    /// "Mon 9 – Sun 15 Mar", with " · so far" while the week runs.
    public static func span(_ week: Week) -> String {
        let sameMonth = GoopFormat.dateLabel(week.from, format: "MMM") == GoopFormat.dateLabel(week.weekEnd, format: "MMM")
        let start = GoopFormat.dateLabel(week.from, format: sameMonth ? "EEE d" : "EEE d MMM")
        let text = start + " – " + GoopFormat.dateLabel(week.weekEnd, format: "EEE d MMM")
        return week.complete ? text : text + " · so far"
    }

    /// "1 of 3 targets met"; while the week runs, "5 days left" (or "Last day" on its Sunday) over "0 of 3 targets met so far";
    /// "No data this week" when every target is `no_data`.
    public static func headline(_ week: Week) -> Headline {
        let statuses = Target.allCases.map { status($0, in: week) }
        if statuses.allSatisfy({ $0 == "no_data" }) { return Headline(number: nil, words: "No data this week", sub: nil) }
        let met = statuses.filter { $0 == "met" }.count, total = Target.allCases.count
        if week.complete { return Headline(number: "\(met)", words: "of \(total) targets met", sub: nil) }
        let left = max(GoopFormat.dates(from: week.to, to: week.weekEnd).count - 1, 0), sub = "\(met) of \(total) targets met so far"
        if left == 0 { return Headline(number: nil, words: "Last day", sub: sub) }
        return Headline(number: "\(left)", words: left == 1 ? "day left" : "days left", sub: sub)
    }

    public static func headlineSpoken(_ week: Week) -> String {
        let line = headline(week)
        return ([line.number, line.words].compactMap { $0 }.joined(separator: " ") + ".") + (line.sub.map { " \($0)." } ?? "")
    }

    /// The card's short cell labels.
    public static func cellLabel(_ target: Target) -> String {
        switch target {
        case .sleep: "SLEEP"
        case .activity: "ZONE MIN"
        case .strength: "STRENGTH"
        }
    }

    public static func tileLabel(_ target: Target) -> String {
        switch target {
        case .sleep: "SLEEP"
        case .activity: "ZONE MINUTES"
        case .strength: "STRENGTH"
        }
    }

    /// The rule under a tile's label: "7 h or more", "Zones 4–5 count 2 times", "Days with strength".
    public static func tileNote(_ target: Target, in week: Week) -> String {
        switch target {
        case .sleep: hours(week.targets.sleep.minMinutes) + " or more"
        case .activity: activityRule(week)
        case .strength: "Days with strength"
        }
    }

    /// The rule under the zone-minute tile, built from the Mac's weight.
    public static func activityRule(_ week: Week) -> String {
        "Zones 4–5 count \(week.targets.activity.vigorousWeight) times" // goop-lint: allow enginenumber: zone names
    }

    /// The count and what it is counted against, as a Sofia value and a Nunito unit.
    public static func progress(_ target: Target, in week: Week) -> (value: String, unit: String) {
        let t = week.targets
        switch target {
        case .sleep: return ("\(t.sleep.metNights)", "of \(t.sleep.nights)")
        case .activity: return (GoopFormat.duration(t.activity.creditMinutes), "of " + GoopFormat.duration(t.activity.minutes))
        case .strength: return ("\(t.strength.metDays)", "of \(t.strength.days)")
        }
    }

    /// Only the nights or days that met the target fill; past the target the bar closes and stops.
    public static func fill(_ target: Target, in week: Week) -> Fill {
        let t = week.targets
        switch target {
        case .sleep: return .segments(total: t.sleep.nights, filled: min(t.sleep.metNights, t.sleep.nights))
        case .strength: return .segments(total: t.strength.days, filled: min(t.strength.metDays, t.strength.days))
        case .activity:
            guard let credit = t.activity.creditMinutes, t.activity.minutes > 0 else { return .fraction(0) }
            return .fraction(min(Double(credit) / Double(t.activity.minutes), 1))
        }
    }

    public static func status(_ target: Target, in week: Week) -> String {
        switch target {
        case .sleep: week.targets.sleep.status
        case .activity: week.targets.activity.status
        case .strength: week.targets.strength.status
        }
    }

    /// MET, SO FAR, NOT MET or NO DATA; nil for a status this app does not know.
    public static func statusWord(_ status: String) -> String? {
        switch status {
        case "met": "MET"
        case "open": "SO FAR"
        case "not_met": "NOT MET"
        case "no_data": "NO DATA"
        default: nil
        }
    }

    /// Why a finished week has no answer: "· 1 night missing". Only `no_data` carries one.
    public static func statusDetail(_ target: Target, in week: Week) -> String? {
        guard status(target, in: week) == "no_data" else { return nil }
        let t = week.targets
        switch target {
        case .sleep: return "· " + missing(t.sleep.missingNights, nights: true)
        case .activity: return "· " + missing(t.activity.missingDays, nights: false)
        case .strength: return "· " + missing(t.strength.missingDays, nights: false)
        }
    }

    /// VoiceOver for a tile: label, count, target and status.
    public static func tileSpoken(_ target: Target, in week: Week) -> String {
        let t = week.targets
        let count = switch target {
        case .sleep: "Sleep, \(t.sleep.metNights) of \(t.sleep.nights) nights of \(hours(t.sleep.minMinutes)) or more"
        case .activity: "Zone minutes, " + spokenDuration(t.activity.creditMinutes) + " of " + spokenDuration(t.activity.minutes)
        case .strength: "Strength, \(t.strength.metDays) of \(t.strength.days) days"
        }
        let word = statusWord(status(target, in: week))?.lowercased()
        let detail = statusDetail(target, in: week).map { String($0.dropFirst(2)) }
        return ([count, word, detail].compactMap { $0 }).joined(separator: ", ")
    }

    /// The workouts tile: the count, the compared week's count and one entry per sport.
    public static func workouts(_ week: Week) -> Workouts {
        var sports = week.workouts.bySport.map { "\($0.displayName) \($0.count)" }
        if week.workouts.detectedEfforts > 0 { sports.append("Detected efforts \(week.workouts.detectedEfforts)") }
        return Workouts(value: "\(week.workouts.total)", unit: "last \(week.workouts.lastWeekTotal)", sports: sports.isEmpty ? "No workouts" : sports.joined(separator: " · "))
    }

    public static func workoutsSpoken(_ week: Week) -> String {
        let tile = workouts(week)
        return "Workouts, \(tile.value), \(compared(week)) \(week.workouts.lastWeekTotal). " + tile.sports.replacingOccurrences(of: " · ", with: ", ")
    }

    public static func stripTitle(_ week: Week) -> String {
        week.complete ? "VS WEEK BEFORE" : "VS SAME DAYS LAST WEEK"
    }

    /// The six values set against the compared week (WR2). Equal shown values get the level dot (WR3).
    public static func strip(_ week: Week) -> [StripItem] {
        let m = week.metrics
        let items: [(String, String, TrendMetricKey, WeekMetric)] = [
            ("RECOVERY", "Recovery", .recovery, m.recovery),
            ("DAY STRAIN", "Day Strain", .strain, m.strain),
            ("SLEEP", "Sleep", .sleepPerformance, m.sleepPerformance),
            ("HRV", "HRV", .hrv, m.hrvRmssdMs),
            ("HOURS", "Hours of sleep", .hours, m.asleepMinutes),
            ("STEPS", "Steps", .steps, m.steps),
        ]
        return items.map { label, name, key, metric in
            let value = key.display(metric.value), last = metric.lastWeek.map { key.display($0) }
            let direction: ComparisonDirection? = if metric.value == nil || last == nil { nil }
                else if value == last { .equal }
                else if let change = metric.change { change > 0 ? .up : change < 0 ? .down : .equal }
                else { nil }
            let unit = key.unit.isEmpty || key.unit == "%" ? nil : key.unit
            let note = last.map { compared(week).prefix(1).uppercased() + compared(week).dropFirst() + " " + $0 + (unit.map { " \($0)" } ?? "") }
            return StripItem(label: label, name: name, metric: key, value: value, unit: unit, compared: last, direction: direction, comparedNote: note)
        }
    }

    /// Under the strip: which nights or days the averages leave out, or that the week has none.
    public static func stripNote(_ week: Week) -> String? {
        let m = week.metrics
        let nights = [m.recovery, m.sleepPerformance, m.hrvRmssdMs, m.asleepMinutes], days = [m.strain, m.steps]
        if (nights + days).allSatisfy({ $0.availableDays == 0 }) { return "No nights or days recorded this week." }
        let nightGap = nights.map { week.daysCounted - $0.availableDays }.max() ?? 0
        let dayGap = days.map { week.daysCounted - $0.availableDays }.max() ?? 0
        let parts = [nightGap > 0 ? "\(nightGap) missing night\(nightGap == 1 ? "" : "s")" : nil,
                     dayGap > 0 ? "\(dayGap) missing day\(dayGap == 1 ? "" : "s")" : nil].compactMap { $0 }
        return parts.isEmpty ? nil : "Averages leave out " + parts.joined(separator: " and ") + "."
    }

    public static func footnote(host: HostName) -> String { "Weeks run Monday to Sunday. Set the targets on \(host.phrase) with ghoops config set." }

    /// VoiceOver for the Trends card, for example "Week in review, Monday 9 to Sunday 15 March, so far. 5 days left. … Sleep, 1 of 5 nights. …".
    public static func cardSpoken(_ week: Week) -> String {
        let t = week.targets
        let from = GoopFormat.dateLabel(week.from, format: "EEEE d"), to = GoopFormat.dateLabel(week.weekEnd, format: "EEEE d MMMM")
        let zones = spokenDuration(t.activity.creditMinutes) + " of " + spokenDuration(t.activity.minutes)
        return "Week in review, \(from) to \(to)\(week.complete ? "" : ", so far"). " + headlineSpoken(week) + " "
            + "Sleep, \(t.sleep.metNights) of \(t.sleep.nights) nights. Zone minutes, \(zones). Strength, \(t.strength.metDays) of \(t.strength.days) days."
    }

    static func compared(_ week: Week) -> String { week.complete ? "week before" : "same days last week" }

    /// 420 → "7 h", 450 → "7 h 30 min".
    static func hours(_ minutes: Int) -> String {
        minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    static func missing(_ count: Int, nights: Bool) -> String {
        "\(count) \(nights ? "night" : "day")\(count == 1 ? "" : "s") missing"
    }

    static func spokenDuration(_ minutes: Int?) -> String {
        guard let minutes else { return "no data" }
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) minutes" }
        return m == 0 ? "\(h) hour\(h == 1 ? "" : "s")" : "\(h) hour\(h == 1 ? "" : "s") \(m)"
    }
}
