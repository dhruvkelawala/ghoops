public enum DialCaption {
    public static func sleep(_ performance: SleepComposite) -> String? {
        guard performance.value == nil else { return nil }
        return ReasonText.score(performance.reason, status: performance.status)
    }

    public static func recovery(_ recovery: Recovery) -> String? {
        guard recovery.value != nil else {
            return ReasonText.score(recovery.reason, status: recovery.status, calibration: recovery.calibration)
        }
        if recovery.calibrating { return "Calibrating" }
        return switch Set(recovery.components?.optionalMissing ?? []) {
        case []: nil
        case ["skin_temperature"]: "No skin temp"
        case ["respiratory_rate"]: "No breathing rate"
        case ["respiratory_rate", "skin_temperature"]: "No breathing or skin temp"
        default: "Partial data"
        }
    }

    public static func strain(_ strain: Strain) -> String? {
        guard strain.value != nil else { return ReasonText.score(strain.reason, status: strain.status) }
        if strain.confidence == .low { return "Low data" }
        guard strain.confidence == .medium, let coverage = strain.hrCoverage else { return nil }
        return "Based on \(GoopFormat.percent(coverage * 100))"
    }
}
