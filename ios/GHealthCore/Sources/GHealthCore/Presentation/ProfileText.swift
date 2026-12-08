import Foundation

/// Every sentence and note of the PROFILE sheet and More's YOU row (onboarding-spec §4.2 to §4.7).
/// Each names the host with `HostName` and holds no engine number: ages, maxima, ranges and defaults come from `status.profile`.
public enum ProfileText {
    /// The value and note of one row.
    public struct Row: Sendable, Equatable {
        public var value: String
        public var note: String?
    }

    // MARK: Main sheet

    public static func lead(host: HostName) -> String { "Two things about you. \(host.subject) works out the rest." }

    public static let healthButton = "FILL FROM APPLE HEALTH"

    public static func footnotes(host: HostName) -> [String] {
        ["Most people leave these as they are.", "\(host.subject) keeps your profile. Change it any time in More."]
    }

    public static func healthFootnote(_ fill: ProfileHealthFill) -> String {
        switch fill {
        case .filled: "Filled in from Apple Health. ghoops only read them."
        case .nothing: "Apple Health shared nothing. Choose them above."
        case .nothingNew: "Apple Health had nothing new. Choose them above."
        }
    }

    public static func sexValue(_ value: String?) -> String {
        switch value {
        case nil: "Not set"
        case "female": "Female"
        case "male": "Male"
        case "not_stated": "Prefer not to say"
        case let other?: other.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    /// `men` or `women`, from the `population` of `trimp_profile.fallback`: the model a null or `not_stated` sex scores with.
    public static func people(_ profile: Profile) -> String? {
        let trimp = profile.trimpProfile
        switch trimp.options.first(where: { $0.id == trimp.fallback })?.population {
        case "male": return "men"
        case "female": return "women"
        default: return nil
        }
    }

    public static func sexNote(_ draft: ProfileDraft, host: HostName) -> String? {
        switch draft.sex {
        case nil: people(draft.stored).map { "Until you choose, Strain is scored as for \($0)" }
        case "not_stated": people(draft.stored).map { "Strain is scored as for \($0)" }
        default: sourceWords(draft.sexSource, host: host)
        }
    }

    /// The year value is a Sofia number; unset reads `Not set` in the row's word style.
    public static func yearValue(_ draft: ProfileDraft) -> String? { draft.birthYear.map(String.init) }

    public static func yearNote(_ draft: ProfileDraft, host: HostName) -> String? {
        if draft.birthYear != nil { return sourceWords(draft.birthYearSource, host: host) }
        let profile = draft.stored
        if let age = profile.fitbitAge { return "Using age \(age) from your Fitbit profile" }
        if profile.maxHrEstimate.value == nil { return "Needed to score Strain" }
        return "Optional while Fitbit's heart-rate zones give your maximum"
    }

    /// MAX HEART RATE on the main sheet: the number (nil shows `—`) and its note, first match wins (§4.2 item 5).
    public static func maxRow(_ draft: ProfileDraft, host: HostName) -> (value: Int?, note: String?) {
        if let measured = draft.maxHrOverride { return (measured, "Your measured maximum") }
        if draft.yearChanged { return (nil, "\(host.subject) works this out when you save") }
        let profile = draft.stored
        // Switching a stored override back to the estimate shows the host's estimate.
        let reading = profile.maxHrOverrideBpm.value == nil ? profile.maxHr : profile.maxHrEstimate
        guard let value = reading.value else { return (nil, "Not known until you add your year of birth") }
        return (Int(value.rounded()), maxSourceNote(reading.source, age: profile.age.value))
    }

    private static func maxSourceNote(_ source: String?, age: Int?) -> String? {
        switch source {
        case "override": "Your measured maximum"
        case "age_predicted_birth_year", "age_predicted_profile": age.map { "Estimated from age \($0)" }
        case "fitbit_zone_peak": "From Fitbit's heart-rate zones"
        case "observed": "Raised by a workout"
        default: nil
        }
    }

    public static func sleepValue(_ draft: ProfileDraft) -> String { GoopFormat.duration(draft.sleepNeed) }

    public static func sleepNote(_ draft: ProfileDraft, host: HostName) -> String? { sourceWords(draft.sleepNeedSource, host: host) }

    /// §4.7. No note names a machine with a possessive.
    public static func sourceWords(_ source: String, host: HostName) -> String? {
        switch source {
        case ProfileSource.default: "Default"
        case ProfileSource.config: "Set on \(host.phrase)"
        case ProfileSource.iphone: "Chosen on this iPhone"
        case ProfileSource.appleHealth: "From Apple Health"
        default: nil
        }
    }

    // MARK: Sub-steps (§4.4)

    /// Names what Prefer not to say changes: Strain's formula and VO2 max's levels (vo2max-spec §10.2, onboarding-critique 4).
    public static func sexFootnote(_ profile: Profile, host: HostName) -> String {
        let first = "\(host.subject) uses this only to pick baselines, such as the formula behind Strain."
        guard let people = people(profile) else { return first + " Prefer not to say shows VO2 max without fitness levels." }
        return first + " Prefer not to say scores Strain as for \(people) and shows VO2 max without fitness levels."
    }

    public static func sexOptionTitle(_ value: String) -> String { sexValue(value).uppercased() }

    public static let healthRowNote = "Apple Health"

    public static func yearFootnote(host: HostName) -> String { "\(host.subject) keeps only the year, so your age never goes stale." }

    public static func fitbitAgeNote(_ age: Int) -> String { "Age \(age)" }

    public static let choose = "Choose"

    public static func maxFootnote(host: HostName) -> String {
        "\(host.subject) estimates your maximum from your year of birth and raises it when a workout goes higher. Use a measured maximum only if a test gave you one."
    }

    /// ESTIMATE FROM AGE's note: the host's estimate, or `—` when it has none or the draft's year changed.
    public static func estimateNote(_ draft: ProfileDraft) -> String {
        guard !draft.yearChanged, let value = draft.stored.maxHrEstimate.value else { return "—" }
        return bpm(Int(value.rounded()))
    }

    public static func bpm(_ value: Int) -> String { "\(value) bpm" }

    public static func sleepFootnote(host: HostName) -> String {
        "Each night's need starts here. \(host.subject) adds time after a hard day or short nights, and takes off naps."
    }

    // MARK: Errors (§4.5)

    public static let notSaved = "NOT SAVED"

    public static func saveFailure(_ error: any Error, host: HostName) -> String {
        if error is ProfileRejection { return rejected(host: host) }
        let client = error as? ClientError ?? ClientError.transportError(error)
        switch client {
        case .offline?: return "ghoops couldn't reach \(host.phrase), so your profile isn't saved. Your choices are kept; save again when \(host.phrase) is back."
        case .timedOut?: return "\(host.subject) is taking too long, so your profile isn't saved. Your choices are kept."
        case .rejected?: return rejected(host: host)
        case let known? where [.unauthorized, .profileMismatch, .storeUnavailable, .incompatibleVersion].contains(known): return known.message(host: host)
        case .rateLimited(let retryAfter)?: return ClientError.rateLimited(retryAfter: retryAfter).message(host: host)
        default: return "\(host.subject) couldn't save your profile. Your choices are kept; try again."
        }
    }

    private static func rejected(host: HostName) -> String {
        "\(host.subject) didn't accept your profile. Your choices are kept; check the marked row and save again."
    }

    /// The caution note on the row a 400 named.
    public static func rejectionNote(_ field: ProfileField, host: HostName) -> String {
        let thing = switch field {
        case .sex: "choice"
        case .birthYear: "year"
        case .maxHrOverrideBpm: "maximum"
        case .sleepBaseNeedMinutes: "sleep need"
        }
        return "\(host.subject) didn't accept this \(thing). Choose again."
    }

    // MARK: More (§4.6)

    public static func moreSummary(_ profile: Profile) -> String {
        var parts: [String] = []
        switch profile.sex.value {
        case nil: parts.append("Sex not set")
        case "not_stated": parts.append("Sex not given")
        case let value?: parts.append(sexValue(value))
        }
        if let year = profile.birthYear.value { parts.append("born \(year)") }
        else if let age = profile.fitbitAge { parts.append("age \(age)") }
        parts.append(profile.maxHr.value.map { "max \(Int($0.rounded())) bpm" } ?? "max —")
        parts.append("sleep need \(GoopFormat.duration(profile.sleepBaseNeedMinutes.value))")
        return parts.joined(separator: " · ")
    }

    public static func moreCaption(_ profile: Profile, host: HostName) -> String? {
        profile.confirmedAt == nil ? "Not confirmed yet. \(host.subject) is using these." : nil
    }

    /// VoiceOver reads `—` as "Not known" (§4.3).
    public static func spoken(_ value: String) -> String { value == "—" ? "Not known" : value }
}
