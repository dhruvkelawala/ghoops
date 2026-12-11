import Foundation

/// Everything a Ridge Home Screen or Lock Screen widget shows, as strings and fractions (widgets-redesign-spec §4, §5, §8).
/// Views map it to tokens and compute nothing themselves. Values come only from the cached snapshot.
public struct RidgeWidgetModel: Sendable, Equatable {
    /// The rows of spec §4.5.
    public enum State: Sendable, Equatable {
        case fresh, stale, staleAfterWake, noData, unpaired, placeholder
    }

    public enum Score: String, CaseIterable, Sendable {
        case sleep, recovery, strain

        public var label: String { rawValue.uppercased() }
        /// The Lock Screen circular label.
        public var shortLabel: String { self == .recovery ? "REC" : label }
        public var title: String { rawValue.capitalized }
        public var percent: Bool { self != .strain }
    }

    public struct ScoreLine: Sendable, Equatable {
        public let score: Score
        public let value: Double?
        /// `93%`, `12.8` or `—`.
        public let text: String
        /// The value without `%`, for the Lock Screen circle (`93`, `12.8`, `—`).
        public let number: String
        public var label: String { score.label }
        /// The meter's fill on the schema range, 0…1; nil draws the track alone.
        public let fraction: Double?
        /// Recovery's band for the meter colour; nil for the other scores and for a missing band.
        public let band: Band3?
        /// Short caption under the meter, if the score needs one.
        public let qualifier: String?
        /// One spoken element, for example `Sleep, 93%`.
        public var spoken: String { spokenReading + spokenSuffix }
        fileprivate let spokenReading: String
        fileprivate let spokenSuffix: String
    }

    public enum Corner: Sendable, Equatable {
        /// The data time and battery (`14:16 · 64%`).
        case data(String)
        /// The stale badge text: the age (`7h`) or the scores' day (`Tue 10`).
        case stale(String)
        case noData
        case none
    }

    public struct HRV: Sendable, Equatable {
        public enum Position: String, Sendable { case within, above, below }
        /// `56` or `—`.
        public let text: String
        public var hasValue: Bool { text != "—" }
        /// Within, above or below the host's typical range; nil while there is no range.
        public let position: Position?
        /// The chip text: the host's range, `Building baseline` or the reason the value is missing.
        public let chip: String
        /// The Amber Is A Pattern Rule: the host flagged HRV as a persistent pattern.
        public let attention: Bool
        public let spoken: String
    }

    public struct WeekBar: Sendable, Equatable {
        public let date: String
        /// Sleep on 0…1; nil leaves a gap.
        public let fraction: Double?
        public let initial: String
        public let isToday: Bool
    }

    public let state: State
    /// Draw the art's no-data look: stale, empty, unpaired, placeholder, or a fresh night without stages.
    public let greyArt: Bool
    /// The night to draw, nil whenever the art is grey.
    public let night: NightRidgeNight?
    /// Last night's stages for the Lock Screen skyline, kept while stale; nil without stages.
    public let stages: NightRidgeNight?
    /// The date passed to the art: the snapshot's `default_date`.
    public let artDate: String
    /// Values draw at `Goop.Opacity.stale`.
    public let dimmed: Bool
    /// Home's sheen and rim, fresh only.
    public let sheen: Bool
    /// `Open ghoops to pair` or `No data yet`; nil while there are values.
    public let message: String?
    public let scores: [ScoreLine]
    /// Last night's bedtime and wake (`23:12 – 06:29`), or `—`.
    public let lastNight: String
    /// Last night's bedtime and wake on their own (`23:12`, `06:29`), or `—`.
    public let bedtime: String
    public let wake: String
    /// `6:55 asleep`, or nil when the minutes are missing.
    public let asleep: String?
    /// The sleep plan's 100 % bedtime (`22:19`), or `—`.
    public let bedBy: String
    public let hrv: HRV
    /// Seven nights ending at `default_date`, oldest first; empty without data.
    public let week: [WeekBar]
    public let corner: Corner
    /// Appended to spoken readings while stale.
    public let spokenSuffix: String
    public var inlineSpoken: String { scores.map(\.spokenReading).joined(separator: ". ") + spokenSuffix }

    public func line(_ score: Score) -> ScoreLine { scores.first { $0.score == score }! }

    public init(cached: CachedSnapshot?, paired: Bool, now: Date) {
        let snapshot = paired ? cached?.snapshot : nil
        let freshness = paired ? cached.map { WidgetFreshness($0, now: now) } : nil
        if !paired { state = .unpaired }
        else if snapshot == nil { state = .noData }
        else if freshness?.pastWake == true { state = .staleAfterWake }
        else if freshness?.stale == true { state = .stale }
        else { state = .fresh }
        message = !paired ? "Open ghoops to pair" : snapshot == nil ? "No data yet" : nil
        let staged = snapshot.flatMap { NightRidgeNight(sleep: $0.sleep) }
        greyArt = state != .fresh || staged == nil
        night = greyArt ? nil : staged
        stages = staged
        artDate = snapshot?.defaultDate ?? GoopFormat.dateKey(now)
        dimmed = state == .stale || state == .staleAfterWake
        sheen = state == .fresh
        spokenSuffix = freshness?.spoken ?? ""
        scores = Score.allCases.map { score in
            Self.line(score, day: snapshot?.day, suffix: freshness?.spoken ?? "")
        }
        let day = snapshot?.day
        if let sleep = day?.sleep, sleep.bedtime != nil, sleep.wakeTime != nil {
            lastNight = GoopFormat.time(sleep.bedtime) + " – " + GoopFormat.time(sleep.wakeTime)
        } else {
            lastNight = "—"
        }
        bedtime = GoopFormat.time(day?.sleep.bedtime)
        wake = GoopFormat.time(day?.sleep.wakeTime)
        asleep = day?.sleep.asleepMinutes.map { GoopFormat.duration($0) + " asleep" }
        bedBy = GoopFormat.time(Self.bedtime(day?.sleepPlan, now: now))
        hrv = Self.hrv(day?.vitals, suffix: freshness?.spoken ?? "")
        week = snapshot.map(Self.week) ?? []
        switch state {
        case .fresh:
            let battery = snapshot.flatMap(BandBattery.visible).map { " · \($0)%" } ?? ""
            corner = .data((freshness?.label ?? "") + battery)
        case .stale, .staleAfterWake: corner = .stale(freshness?.badge ?? "—")
        case .noData: corner = .noData
        case .unpaired, .placeholder: corner = .none
        }
    }

    private init(placeholderAt now: Date) {
        state = .placeholder
        greyArt = true
        night = nil
        stages = nil
        artDate = GoopFormat.dateKey(now)
        dimmed = false
        sheen = false
        message = nil
        scores = Score.allCases.map { Self.line($0, day: nil, suffix: "") }
        lastNight = "—"
        bedtime = "—"
        wake = "—"
        asleep = nil
        bedBy = "—"
        hrv = Self.hrv(nil, suffix: "")
        week = []
        corner = .none
        spokenSuffix = ""
    }

    /// The widget gallery's placeholder: grey ridge and empty values, drawn redacted.
    public static func placeholder(now: Date) -> RidgeWidgetModel { RidgeWidgetModel(placeholderAt: now) }

    private static func line(_ score: Score, day: Day?, suffix: String) -> ScoreLine {
        let (value, band, qualifier, spokenNote): (Double?, Band3?, String?, String?) = switch score {
        case .sleep: (day?.sleep.performance.value.map(Double.init), nil, nil, nil)
        case .recovery:
            (day?.recovery.value.map(Double.init), day?.recovery.band,
             day?.recovery.value != nil && day?.recovery.calibrating == true ? "Calibrating" : nil,
             day.flatMap { DialCaption.recoverySpoken($0.recovery) })
        case .strain:
            (day?.strain.value, nil, nil, day.flatMap { DialCaption.strainSpoken($0.strain) })
        }
        let number = GoopFormat.number(value, decimals: score == .strain ? 1 : 0)
        let text = value == nil ? "—" : number + (score.percent ? "%" : "")
        let fraction = value.map { min(max($0 / maximum(score), 0), 1) }
        let spokenQualifier = spokenNote.map { ", \($0)" } ?? ""
        let soFar = value != nil && score == .strain && day?.strain.status == .inProgress ? ", so far" : ""
        return ScoreLine(score: score, value: value, text: text, number: value == nil ? "—" : number, fraction: fraction, band: band,
                         qualifier: qualifier, spokenReading: "\(score.title), \(text)\(spokenQualifier)\(soFar)", spokenSuffix: suffix)
    }

    /// The schema range of each score (contract §5): Sleep and Recovery 0 to 100 %, Strain 0 to 21.
    private static func maximum(_ score: Score) -> Double { score == .strain ? 21 : 100 }

    /// The sleep plan's 100 % goal, shown only while the plan is `ok` and before its wake target.
    private static func bedtime(_ plan: SleepPlan?, now: Date) -> Date? {
        guard let plan, plan.status == .ok, let wake = plan.wakeTarget, now < wake else { return nil }
        return plan.goals.first { $0.pct == 100 }?.bedtime
    }

    private static func hrv(_ vitals: Vitals?, suffix: String) -> HRV {
        let vital = vitals?.metrics.hrvRmssd
        let available = vital?.status == .available
        let text = GoopFormat.number(available ? vital?.value : nil)
        let position = vital.flatMap { vital -> HRV.Position? in
            guard available, vital.rangeLow != nil, vital.rangeHigh != nil else { return nil }
            return vital.position.flatMap(HRV.Position.init)
        }
        let chip: String
        let state: String
        if !available {
            chip = ReasonText.metric(vital?.status ?? .missing)
            state = chip
        } else if let position {
            chip = "\(GoopFormat.number(vital?.rangeLow)) – \(GoopFormat.number(vital?.rangeHigh))"
            state = "\(position.rawValue) typical range \(GoopFormat.number(vital?.rangeLow)) to \(GoopFormat.number(vital?.rangeHigh))"
        } else {
            chip = "Building baseline"
            state = "building baseline"
        }
        return HRV(text: text, position: position, chip: chip, attention: vitals?.inAttention("hrv_rmssd") == true,
                   spoken: "HRV, \(text) milliseconds, \(state)\(suffix)")
    }

    private static func week(_ snapshot: Snapshot) -> [WeekBar] {
        let rows = Dictionary(snapshot.days.days.map { ($0.date, $0) }, uniquingKeysWith: { _, last in last })
        return (-6...0).map { offset in
            let date = GoopFormat.addingDays(offset, to: snapshot.defaultDate)
            let initial = GoopFormat.dateValue(date).map { String(GoopFormat.weekdayShort($0).prefix(1)) } ?? ""
            let fraction = rows[date]?.sleepPerformance.map { min(max(Double($0) / 100, 0), 1) }
            return WeekBar(date: date, fraction: fraction, initial: initial, isToday: offset == 0)
        }
    }
}
