import Foundation

public enum JournalText {
    public static func openingDay(at now: Date, defaultDate: String) -> String {
        let hour = ReportingZone("Europe/London").calendar.component(.hour, from: now)
        return hour < 12 ? journalDate(forRecovery: defaultDate) : defaultDate
    }

    public static func dateLabel(_ date: String) -> String { GoopFormat.dateLabel(date, format: "EEE d MMM") }

    public static func impactValue(_ row: JournalImpactBehaviour, decimals: Int = 1) -> (text: String, direction: ComparisonDirection?) {
        guard row.status == "ok", let difference = row.difference, difference.isFinite else { return ("—", nil) }
        let points = GoopFormat.number(abs(difference), decimals: decimals)
        switch row.direction {
        case "higher": return ("+\(points)", .up)
        case "lower": return ("−\(points)", .down)
        default: return ("—", nil)
        }
    }

    public static func impactFootnote(windowDays: Int?) -> String {
        let window = windowDays.map { "Average Recovery after yes minus after no, over the last \($0) days. " } ?? ""
        return window + "Days you didn't tap count as no. Associated with, not caused by. Fewer mornings make it less certain."
    }

    public static func tapStatus(_ count: Int) -> String {
        count == 0 ? "Nothing tapped. A normal night." : "\(count) tapped"
    }

    public static func recoveryNote(_ count: Int) -> String {
        count == 0 ? "Nothing tapped the night before" : "\(count) tapped the night before"
    }

    public static func resultNote(_ row: JournalImpactBehaviour) -> String {
        "\(row.yesMornings) yes · \(row.noMornings) no"
    }

    public enum ImpactGroup: String {
        case unclear, insufficient

        public func text(members: [(name: String, impact: JournalImpactBehaviour)], minAnswers: Int?)
            -> (title: String, note: String, accessibilityLabel: String) {
            let title = self == .unclear ? "No clear difference yet" : "Needs more nights"
            let minimum = (self == .insufficient ? minAnswers : nil).map { " Needs \($0) of each." } ?? ""
            let names = members.map(\.name).joined(separator: ", ")
            let spoken = members.map { "\($0.name), \($0.impact.yesMornings) yes, \($0.impact.noMornings) no." }.joined(separator: " ")
            return (title, minimum.isEmpty ? names : names + "." + minimum, "\(title). \(spoken)\(minimum)")
        }
    }

    public static func firstDay(minAnswers: Int?) -> String {
        guard let minAnswers else { return "Results appear once a habit has enough mornings after tapped and untapped nights." }
        return "Results appear once a habit has \(minAnswers) mornings after a tapped night and \(minAnswers) after an untapped one."
    }

    public static func firstDayFootnote(host: HostName) -> String {
        "Days you didn't tap count as no, from the first day you tap something. Your taps stay on \(host.phrase)."
    }

    /// The journal date whose answers may affect the Recovery of `recoveryDate` (journal-spec §3).
    public static func journalDate(forRecovery recoveryDate: String) -> String { GoopFormat.addingDays(-1, to: recoveryDate) }
}
