public struct VO2Text: Sendable {
    public enum Level: String, CaseIterable, Sendable {
        case low, belowAverage = "below_average", aboveAverage = "above_average", high

        public var name: String {
            switch self {
            case .low: "Low"
            case .belowAverage: "Below average"
            case .aboveAverage: "Above average"
            case .high: "High"
            }
        }

        public var label: String { name.uppercased() }

        fileprivate var suggestion: [String] {
            let advice = switch self {
            case .low: "Build a base first: brisk walks or easy rides most days, adding time before speed."
            case .belowAverage: "Keep the easy days and add one harder session a week, where talking takes effort."
            case .aboveAverage: "Add one interval session a week, such as 4 hard 4-minute efforts with 3 easy minutes between." // goop-lint: allow enginenumber: training advice
            case .high: "Keep mostly easy volume with one or two hard sessions, and change them every few weeks."
            }
            var lines = [advice, "Fitness changes over weeks, not days."]
            if self == .low || self == .belowAverage {
                lines.append("If you have a heart condition, check with a clinician before hard exercise.")
            }
            return lines
        }
    }

    private let vo2: VO2Max
    private let constants: VO2Constants?

    public init(_ vo2: VO2Max, constants: VO2Constants?) {
        self.vo2 = vo2
        self.constants = constants
    }

    public var value: String { TrendMetricKey.vo2Max.display(vo2.value) }
    public var level: Level? { vo2.level.flatMap(Level.init(rawValue:)) }

    public var sourceLabel: String? {
        guard vo2.value != nil else { return "No estimate yet" }
        switch vo2.source {
        case "ghoops_estimate": return "ghoops estimate"
        case "google_health": return "From Fitbit"
        default: return nil
        }
    }

    public var cardNote: String? {
        if vo2.value != nil {
            return vo2.levelReason == "sex_unset" ? "Levels need your sex for baselines. Set it in More, Profile." : nil
        }
        switch vo2.reason {
        case .insufficientRestingHr:
            guard let restingProgress, let constants else { return "Needs more resting heart rate data" }
            return "Needs resting heart rate on \(restingProgress.needed) of \(constants.restingDays) days"
        case .maxHrUnknown: return missingDetail
        default: return nil
        }
    }

    public var restingProgress: (days: Int, needed: Int)? {
        guard vo2.value == nil, vo2.reason == .insufficientRestingHr,
              let days = vo2.restingDays, let constants else { return nil }
        return (days, constants.restingMinDays)
    }

    public var missingDetail: String {
        switch vo2.reason {
        case .insufficientRestingHr:
            if let restingProgress, let constants {
                return "ghoops needs resting heart rate on \(restingProgress.needed) of the last \(constants.restingDays) days. Wear your band overnight and it fills in by itself."
            }
            return "ghoops needs more resting heart rate data. Wear your band overnight and it fills in by itself."
        case .maxHrUnknown:
            return "ghoops needs your age or a maximum heart rate. Add them in More, Profile."
        default:
            return "No estimate yet"
        }
    }

    public var levelsNote: String? {
        switch vo2.levelReason {
        case "sex_unset": "Levels need your sex for baselines."
        case "sex_not_stated": "You chose not to give your sex, so ghoops shows no levels."
        default: nil
        }
    }

    public var suggestion: [String] { vo2.value == nil ? [] : (level ?? .belowAverage).suggestion }

    // MARK: Cardio Fitness screen and sheet (spec §6.2–§6.4)

    /// The label above the value: the level, or LATEST without one.
    public var summaryLabel: String { level?.label ?? "LATEST" }

    /// "men 30–39" from the host's group row; nil without a row.
    public var group: String? {
        guard let group = constants?.group else { return nil }
        let people = switch group.sex {
        case "female": "women"
        case "male": "men"
        default: group.sex
        }
        return "\(people) \(group.ageFrom)–\(group.ageTo)"
    }

    public var nextLevel: Level? {
        guard let level, let index = Level.allCases.firstIndex(of: level), index + 1 < Level.allCases.count else { return nil }
        return Level.allCases[index + 1]
    }

    /// True when the card note and the screen sentence are the Profile nudge, which opens the PROFILE sheet (§10.4).
    public var opensProfile: Bool { vo2.value != nil && vo2.levelReason == "sex_unset" }

    /// "Above average for men 30–39. 3.1 more reaches High." With no level, only the profile nudge, and only for sex_unset.
    public var sentence: String? {
        guard vo2.value != nil else { return nil }
        guard let level, let group else { return cardNote }
        let first = "\(level.name) for \(group)."
        guard let next = nextLevel, let gap = vo2.toNextLevel else { return first }
        return first + " \(TrendMetricKey.vo2Max.display(gap)) more reaches \(next.name)."
    }

    /// The gap card's title: TO REACH ‹NEXT›, STAY HIGH, or TO IMPROVE without a level. Nil without a value.
    public var reachTitle: String? {
        guard vo2.value != nil else { return nil }
        guard level != nil else { return "TO IMPROVE" }
        return nextLevel.map { "TO REACH \($0.label)" } ?? "STAY HIGH"
    }

    /// The gap card's number, when there is a next level.
    public var gap: String? {
        guard nextLevel != nil, let gap = vo2.toNextLevel else { return nil }
        return TrendMetricKey.vo2Max.display(gap)
    }

    /// The four levels with their ranges, from the host's edges; nil without them.
    public var scale: LevelScale? {
        guard let edges = constants?.levels else { return nil }
        let number = { (value: Double) in GoopFormat.number(value, decimals: 1) }
        // Edges are 1 dp and lower edges inclusive (contract), so a level ends one tenth below the next edge.
        let ranges = ["<\(number(edges.belowAverage))",
                      "\(number(edges.belowAverage))–\(number(edges.aboveAverage - 0.1))",
                      "\(number(edges.aboveAverage))–\(number(edges.high - 0.1))",
                      "\(number(edges.high))+"]
        return LevelScale(bands: zip(Level.allCases, ranges).map { LevelScale.Band(name: $0.label, range: $1, tone: .trend) })
    }

    public var levelIndex: Int? { level.flatMap { Level.allCases.firstIndex(of: $0) } }

    /// The current level's edges for the chart's shading; an open end is nil (Low has no floor, High no ceiling).
    public var band: (low: Double?, high: Double?)? {
        guard let edges = constants?.levels, let level else { return nil }
        switch level {
        case .low: return (nil, edges.belowAverage)
        case .belowAverage: return (edges.belowAverage, edges.aboveAverage)
        case .aboveAverage: return (edges.aboveAverage, edges.high)
        case .high: return (edges.high, nil)
        }
    }

    /// Under the ALL LEVELS scale on the screen.
    public var levelsSource: String? {
        guard let group, constants?.levels != nil else { return nil }
        return "Compared with lab tests of \(group) (FRIEND registry, 2022)." // goop-lint: allow enginenumber: citation year
    }

    /// Under the LEVELS scale on the sheet.
    public var levelsSheetSource: String? {
        guard let group, constants?.levels != nil else { return nil }
        return "\(group.prefix(1).uppercased() + group.dropFirst()), from the FRIEND registry's treadmill tests (2022)." // goop-lint: allow enginenumber: citation year
    }

    public static func maxSource(_ source: String) -> String? {
        switch source {
        case "age_predicted_profile", "age_predicted_birth_year": "Age formula"
        case "observed": "Your workouts"
        case "fitbit_zone_peak": "Fitbit's zones"
        case "override": "Your setting"
        default: nil
        }
    }

    /// "Middle value of 14 of 14 days"; nil without the host's window.
    public var restingNote: String? {
        guard let days = vo2.restingDays, let window = constants?.restingDays else { return nil }
        return "Middle value of \(days) of \(window) days"
    }

    /// The breakdown's title: GHOOPS'S ESTIMATE when Fitbit's value is the one showing.
    public var estimateTitle: String { vo2.source == "google_health" ? "ghoops's estimate" : "The estimate" }

    /// "Cardio fitness, 46.1 millilitres per kilogram per minute, above average, ghoops estimate".
    public var spoken: String {
        guard vo2.value != nil else { return "Cardio fitness, no estimate yet" + (cardNote.map { ", \($0)" } ?? "") }
        let parts = ["Cardio fitness", "\(value) millilitres per kilogram per minute", level?.name.lowercased(), sourceLabel]
        return parts.compactMap { $0 }.joined(separator: ", ")
    }
}
