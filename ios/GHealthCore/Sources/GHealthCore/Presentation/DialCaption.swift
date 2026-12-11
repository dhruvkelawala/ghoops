public enum DialCaption {
    public static func sleep(_ performance: SleepComposite) -> String? {
        guard performance.value == nil else { return nil }
        return ReasonText.score(performance.reason, status: performance.status)
    }

    public static func recovery(_ recovery: Recovery) -> String? {
        guard recovery.value != nil else {
            return ReasonText.score(recovery.reason, status: recovery.status, calibration: recovery.calibration)
        }
        return recovery.calibrating ? "Calibrating" : nil
    }

    public static func strain(_ strain: Strain) -> String? {
        guard strain.value == nil else { return nil }
        return ReasonText.score(strain.reason, status: strain.status)
    }

    public static func recoverySpoken(_ recovery: Recovery) -> String? {
        guard recovery.value != nil else { return nil }
        var parts: [String] = []
        if recovery.calibrating { parts.append("calibrating") }
        let missing: String? = switch Set(recovery.components?.optionalMissing ?? []) {
        case []: nil
        case ["skin_temperature"]: "no skin temp"
        case ["respiratory_rate"]: "no breathing rate"
        case ["respiratory_rate", "skin_temperature"]: "no breathing or skin temp"
        default: "partial data"
        }
        if let missing { parts.append(missing) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }

    public static func strainSpoken(_ strain: Strain) -> String? {
        guard strain.value != nil else { return nil }
        if strain.confidence == .low { return "low data" }
        guard strain.confidence == .medium, let coverage = strain.hrCoverage else { return nil }
        return "based on \(GoopFormat.percent(coverage * 100))"
    }
}
