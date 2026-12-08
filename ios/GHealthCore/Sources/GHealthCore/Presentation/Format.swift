import Foundation

public enum Format {
    public static func number(_ value: Double?, decimals: Int = 0) -> String {
        guard let value else { return "—" }
        return value.formatted(.number.precision(.fractionLength(decimals)))
    }
    public static func hours(_ minutes: Int?) -> String {
        guard let minutes else { return "—" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
    public static func time(_ value: Date?) -> String { GoopFormat.time(value) }
    public static func date(_ date: String) -> String { GoopFormat.dateLabel(date, format: "EEE d MMM") }
    public static func relative(_ date: Date?, now: Date) -> String {
        guard let date else { return "never" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .short
        return formatter.localizedString(for: date, relativeTo: now)
    }
    public static func band(_ raw: String?) -> String {
        raw?.replacingOccurrences(of: "_", with: " ").capitalized ?? ""
    }
    public static func arrow(_ value: Double?, baseline: Double?) -> String {
        guard let value, let baseline, baseline != 0, abs(value - baseline) / abs(baseline) > 0.05 else { return "" }
        return value > baseline ? " ↑" : " ↓"
    }
}
