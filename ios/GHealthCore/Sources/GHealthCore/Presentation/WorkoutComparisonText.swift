public enum WorkoutComparisonText {
    public static func footnote(_ comparison: WorkoutComparison?) -> String? {
        guard let comparison else { return nil }
        let basis: String
        switch comparison.basis {
        case "detected":
            basis = "detected efforts"
        case "sport":
            guard let sport = comparison.sport, !sport.isEmpty else { return nil }
            basis = ActivitySport.all.first { $0.id == sport }?.name ?? Format.band(sport)
        default:
            return nil
        }
        return "Compared with your usual \(basis): \(comparison.count) sessions in the last \(comparison.windowDays) days. A higher heart rate isn't better or worse on its own."
    }
}
