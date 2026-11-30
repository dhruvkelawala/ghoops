import Foundation

public enum JournalText {
    public enum HomeDay: String, CaseIterable, Sendable {
        case lastNight = "LAST NIGHT"
        case tonight = "TONIGHT"

        public func date(defaultDate: String) -> String {
            self == .lastNight ? JournalText.journalDate(forRecovery: defaultDate) : defaultDate
        }
    }

    public static func homeDay(at now: Date) -> HomeDay {
        GoopFormat.calendar.component(.hour, from: now) < 12 ? .lastNight : .tonight
    }

    public static func dateLabel(_ date: String) -> String { GoopFormat.dateLabel(date, format: "EEE d MMM") }

    public static func homeFootnote(date: String) -> String {
        "\(dateLabel(date)). Tap only what happened. Anything you don't tap counts as no."
    }

    public static func recoveryFootnote(date: String, startedOn: String?) -> String {
        let counts = if let startedOn, date >= startedOn {
            "Anything you don't tap counts as no."
        } else {
            "This day counts only if you tap something."
        }
        return "The day before this Recovery. \(counts) Your taps stay on your Mac."
    }

    public static func impactNote(_ row: JournalImpactBehaviour, minAnswers: Int?) -> String {
        if row.status == "unclear" {
            return "No clear difference yet: \(row.yesMornings) mornings after yes, \(row.noMornings) after no."
        }
        let counts = "\(row.yesMornings) yes · \(row.noMornings) no"
        guard row.status == "insufficient", let minAnswers else { return counts }
        return "\(counts) · needs \(minAnswers) of each"
    }

    public static func impactValue(_ row: JournalImpactBehaviour) -> (text: String, direction: ComparisonDirection?) {
        guard row.status == "ok", let difference = row.difference, difference.isFinite else { return ("—", nil) }
        let points = GoopFormat.number(abs(difference), decimals: 1)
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

    /// The journal date whose answers may affect the Recovery of `recoveryDate` (journal-spec §3).
    public static func journalDate(forRecovery recoveryDate: String) -> String { GoopFormat.addingDays(-1, to: recoveryDate) }
}
