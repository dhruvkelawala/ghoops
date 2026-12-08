import Foundation

public enum Insights {
    public static func recovery(_ recovery: Recovery, pending: Bool = false, constants: ScoreConstants? = nil, host: HostName = .unknown) -> String {
        if pending { return updating("Your Recovery", host: host) }
        guard recovery.value != nil else {
            if recovery.reason == .insufficientBaseline {
                return "Recovery is calibrating: \(recovery.calibration.nightsUsed) of \(recovery.calibration.valuesNeeded) nights so far. It starts once ghoops has \(recovery.calibration.valuesNeeded) nights of your HRV and non-REM heart rate."
            }
            return sentence(ReasonText.score(recovery.reason, status: recovery.status, calibration: recovery.calibration))
        }
        var parts: [String] = []
        if let components = recovery.components {
            if let baseline = recoveryBaseline(components, steady: constants?.comparison?.steadySd) {
                parts.append(baseline)
            }
            if components.respiratoryRatePenalty > 0 { parts.append("A raised breathing rate overnight took \(GoopFormat.number(components.respiratoryRatePenalty, decimals: 1)) points off.") }
            if components.skinTempPenalty > 0 { parts.append("A raised skin temperature overnight took \(GoopFormat.number(components.skinTempPenalty, decimals: 1)) points off.") }
        }
        if let band = recovery.band { parts.append("Recovery is \(band.rawValue) today.") }
        if recovery.calibrating { parts.append("It is still calibrating.") }
        return parts.joined(separator: " ")
    }

    private static func recoveryBaseline(_ components: RecoveryComponents, steady: Double?) -> String? {
        func direction(_ z: Double) -> ComparisonDirection? {
            Steady.direction(value: z, reference: 0, steady: steady, scale: "linear")
        }
        guard let hrv = direction(components.hrvZ), let heartRate = direction(components.nonRemHrZ) else { return nil }
        switch (hrv, heartRate) {
        case (.up, .up): return "Your HRV is above baseline while your non-REM heart rate is higher than usual."
        case (.up, .equal): return "Your HRV is above baseline and your non-REM heart rate is near baseline."
        case (.up, .down): return "Your HRV is above baseline and your non-REM heart rate is lower than usual."
        case (.equal, .up): return "Your HRV is near baseline while your non-REM heart rate is higher than usual."
        case (.equal, .equal): return "Your HRV and non-REM heart rate are both near baseline."
        case (.equal, .down): return "Your HRV is near baseline and your non-REM heart rate is lower than usual."
        case (.down, .up): return "Your HRV is below baseline and your non-REM heart rate is higher than usual."
        case (.down, .equal): return "Your HRV is below baseline while your non-REM heart rate is near baseline."
        case (.down, .down): return "Your HRV is below baseline while your non-REM heart rate is lower than usual."
        }
    }

    public static func strain(_ strain: Strain, workouts: [Workout], isToday: Bool, target: StrainTarget? = nil, recoveryBand: Band3? = nil, constants: ScoreConstants?, pending: Bool = false, host: HostName = .unknown) -> String {
        if pending { return updating("Your Day Strain", host: host) }
        var parts: [String] = []
        if let target {
            let showPosition = strain.confidence != .low && target.reason != .lowCoverage
            parts.append(targetSentence(target, isToday: isToday, band: recoveryBand, showPosition: showPosition))
        }
        guard strain.value != nil else {
            parts.append(sentence(ReasonText.score(strain.reason, status: strain.status)))
            return parts.filter { !$0.isEmpty }.joined(separator: " ")
        }
        if let edges = constants?.strain.bands {
            let d = GoopFormat.number(edges.moderate, decimals: 1)
            let s = GoopFormat.number(edges.strenuous, decimals: 1)
            let a = GoopFormat.number(edges.allOut, decimals: 1)
            switch strain.band {
            case .light: parts.append("Strain under \(d) is considered light.")
            case .moderate: parts.append("Strain between \(d) and \(GoopFormat.number(edges.strenuous - 0.1, decimals: 1)) is considered moderate.")
            case .strenuous: parts.append("Strain between \(s) and \(GoopFormat.number(edges.allOut - 0.1, decimals: 1)) is considered strenuous.")
            case .allOut: parts.append("Strain of \(a) or more is considered all out.")
            default: break
            }
            if let workout = workouts.filter({ ($0.strain ?? 0) >= edges.moderate }).max(by: { $0.strain! < $1.strain! }) {
                let hour = GoopFormat.calendar.component(.hour, from: workout.start)
                let part = (5...11).contains(hour) ? "morning" : (12...16).contains(hour) ? "afternoon" : (17...21).contains(hour) ? "evening" : "night"
                let name = workout.kind == "detected" || workout.category == "detected" ? "a detected effort" : workout.displayName?.lowercased() ?? "a detected effort"
                parts.append("Your heart worked hardest during \(name) \(isToday ? "this" : "in the") \(part).")
            }
        }
        if let coverage = strain.hrCoverage, let confidence = strain.confidence, confidence != .high { parts.append("This is based on \(GoopFormat.number(coverage * 100))% of the day's heart rate.") }
        if strain.status == .inProgress { parts.append("Strain keeps building until you sleep.") }
        return parts.joined(separator: " ")
    }

    /// The sentence for a score the Mac is recalculating after a sleep edit.
    public static func updating(_ subject: String, host: HostName) -> String {
        "\(subject) will update once \(host.phrase) has the change to your sleep."
    }

    /// While a sleep edit waits for the Mac, only the phone's projected hours are shown.
    public static func sleep(_ sleep: Sleep, pending: Bool = false, host: HostName = .unknown) -> String {
        SleepScore.insight(sleep, pending: pending, host: host)
    }

    /// The Trends week view's sentence from the Mac's weekly HRV position (scores.md §5.3), or nil for any other position.
    public static func hrvWeek(position: String?, days: Int) -> String? {
        guard let position, ["within", "below", "above"].contains(position) else { return nil }
        return "Your \(days)-day HRV average is \(position) your usual range."
    }

    public static func trend(metric: TrendMetricKey, length: Int, available: Int, average: Double?,
                             range: ClosedRange<Double>? = nil, week: String? = nil, comparison: ComparisonConstants? = nil,
                             priorDirection: ComparisonDirection? = nil, omittedOpenDay: Bool = false) -> String {
        let openNote = omittedOpenDay ? " Today is still in progress and isn't in the average." : ""
        guard available > 0, let average else { return "No \(metric.summaryName) data in these \(length) days." + openNote }
        let decimals = metric.decimals(comparison: comparison)
        var text: String
        if let week {
            text = week
        } else if comparison == nil, priorDirection == nil, let range {
            let position = average < range.lowerBound ? "below" : average > range.upperBound ? "above" : "within"
            text = "Your average \(metric.summaryName) over these \(length) days was \(position) its typical range (\(metric.display(range.lowerBound, decimals: decimals)) - \(metric.display(range.upperBound, decimals: decimals)))."
        } else {
            text = "Your average \(metric.summaryName) over these \(length) days was \(metric.display(average, includeUnit: true, decimals: decimals))."
            if let priorDirection {
                switch priorDirection {
                case .up: text += " That's higher than the \(length) days before."
                case .down: text += " That's lower than the \(length) days before."
                case .equal: text += " That's about the same as the \(length) days before."
                }
            }
        }
        // A year always says how many days it holds (trends-year-spec.md §3.3): most of it may predate the store.
        if available < length && (week != nil || (comparison == nil && priorDirection == nil) || length == TrendWindow.Range.year.length) {
            text += " \(available) of \(length) days have data."
        }
        return text + openNote
    }

    private static func targetSentence(_ target: StrainTarget, isToday: Bool, band: Band3?, showPosition: Bool) -> String {
        if target.status == .pending { return "Today's target appears when Recovery is ready." }
        if target.status == .unavailable { return "There is no target without a Recovery score." }
        guard target.status == .ok, let low = target.low, let high = target.high, let band else { return "" }
        let intent = target.intent == "restore" ? " on a restore day" : target.intent == "overreach" ? " on an overreach day" : ""
        var text = "\(isToday ? "Today's target is" : "The target was") \(GoopFormat.number(low, decimals: 1)) to \(GoopFormat.number(high, decimals: 1)) for \(band.rawValue) recovery\(intent). The target is ghoops' own rule of thumb, not a published method."
        if showPosition, let position = target.position { text += " \(isToday ? "You are" : "You finished") \(position) it." }
        return text
    }

    static func sentence(_ text: String) -> String { text.hasSuffix(".") ? text : text + "." }
}
