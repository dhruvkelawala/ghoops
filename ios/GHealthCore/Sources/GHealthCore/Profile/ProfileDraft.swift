import Foundation

/// The four keys `PUT /v2/profile` replaces, as the host names them (onboarding-spec §3.1).
public enum ProfileField: String, CaseIterable, Sendable {
    case sex
    case birthYear = "birth_year"
    case maxHrOverrideBpm = "max_hr_override_bpm"
    case sleepBaseNeedMinutes = "sleep_base_need_minutes"
}

/// Where a profile value came from (spec P18).
public enum ProfileSource {
    public static let `default` = "default"
    public static let config = "config"
    public static let iphone = "iphone"
    public static let appleHealth = "apple_health"
}

/// A choice in the YEAR OF BIRTH sub-step (§4.4).
public enum ProfileYearChoice: Sendable, Equatable {
    case appleHealth
    case fitbit
    case chosen(Int)
}

/// A choice in the MAX HEART RATE sub-step (§4.4).
public enum ProfileMaxChoice: Sendable, Equatable {
    case estimate
    case measured(Int)
}

/// A choice in the BASE SLEEP NEED sub-step (§4.4).
public enum ProfileSleepChoice: Sendable, Equatable {
    case hostDefault
    case own(Int)
}

/// What a FILL FROM APPLE HEALTH read did to the draft (§4.2 item 4).
public enum ProfileHealthFill: Sendable, Equatable {
    /// It filled one or both rows.
    case filled
    /// It found nothing, or access was denied (P6).
    case nothing
    /// It found values, but only for rows already set.
    case nothingNew
}

/// The PROFILE sheet's open draft. It starts from the host's `status.profile` and holds the person's choices until SAVE PROFILE.
/// Every default, range and option comes from the stored profile; the draft keeps no copy of an engine value (The Profile Rule).
public struct ProfileDraft: Sendable, Equatable {
    public private(set) var stored: Profile
    public private(set) var sex: String?
    public private(set) var sexSource: String
    public private(set) var birthYear: Int?
    public private(set) var birthYearSource: String
    public private(set) var maxHrOverride: Int?
    public private(set) var maxHrOverrideSource: String
    public private(set) var sleepNeed: Int
    public private(set) var sleepNeedSource: String
    /// The Apple Health read this sheet made, if any. Dropped with the draft.
    public private(set) var health: HealthProfileRead?
    public private(set) var healthFill: ProfileHealthFill?

    /// The sleep-need wheel's step in minutes (§4.4). A layout choice, not an engine number.
    public static let sleepStep = 5

    public init(profile: Profile) {
        stored = profile
        sex = profile.sex.value
        sexSource = profile.sex.source
        birthYear = profile.birthYear.value
        birthYearSource = profile.birthYear.source
        maxHrOverride = profile.maxHrOverrideBpm.value
        maxHrOverrideSource = profile.maxHrOverrideBpm.source
        sleepNeed = profile.sleepBaseNeedMinutes.value
        sleepNeedSource = profile.sleepBaseNeedMinutes.source
    }

    /// Takes a newer `status.profile` (after a 400 the phone refreshes, so the wheels pick up new limits) and keeps every choice.
    public mutating func rebase(onto profile: Profile) { stored = profile }

    /// True when the draft's year differs from the stored one, so only the host can say what the maximum will be.
    public var yearChanged: Bool { birthYear != stored.birthYear.value }

    /// FILL FROM APPLE HEALTH shows while sex or year is unset and the sheet hasn't read Apple Health yet (P16(2)).
    public var offersHealth: Bool { health == nil && (sex == nil || birthYear == nil) }

    // MARK: Apple Health

    /// Fills only rows still unset (P11). A value for a row already set waits in that row's sub-step.
    @discardableResult
    public mutating func fill(from read: HealthProfileRead) -> ProfileHealthFill {
        health = read
        var filled = false
        if sex == nil, let value = read.sex, stored.sex.options.contains(value) {
            sex = value
            sexSource = ProfileSource.appleHealth
            filled = true
        }
        if birthYear == nil, let year = read.birthYear {
            birthYear = year
            birthYearSource = ProfileSource.appleHealth
            filled = true
        }
        let result: ProfileHealthFill = filled ? .filled : read.isEmpty ? .nothing : .nothingNew
        healthFill = result
        return result
    }

    // MARK: Choices

    /// One of `sex.options`. The row Apple Health reported counts as from Apple Health; the stored value keeps its source.
    public mutating func chooseSex(_ value: String) {
        guard stored.sex.options.contains(value) else { return }
        sex = value
        if value == stored.sex.value { sexSource = stored.sex.source }
        else if value == health?.sex { sexSource = ProfileSource.appleHealth }
        else { sexSource = ProfileSource.iphone }
    }

    public mutating func choose(_ choice: ProfileYearChoice) {
        switch choice {
        case .appleHealth:
            guard let year = health?.birthYear else { return }
            birthYear = year
            birthYearSource = ProfileSource.appleHealth
        case .fitbit:
            birthYear = nil
            birthYearSource = ProfileSource.default
        case .chosen(let year):
            birthYear = year
            birthYearSource = Self.source(for: year, stored: stored.birthYear.value, storedSource: stored.birthYear.source)
        }
    }

    public mutating func choose(_ choice: ProfileMaxChoice) {
        switch choice {
        case .estimate:
            maxHrOverride = nil
            maxHrOverrideSource = ProfileSource.default
        case .measured(let value):
            maxHrOverride = value
            maxHrOverrideSource = Self.source(for: value, stored: stored.maxHrOverrideBpm.value, storedSource: stored.maxHrOverrideBpm.source)
        }
    }

    public mutating func choose(_ choice: ProfileSleepChoice) {
        let need = stored.sleepBaseNeedMinutes
        switch choice {
        case .hostDefault:
            sleepNeed = need.default
            sleepNeedSource = ProfileSource.default
        case .own(let value):
            sleepNeed = value
            sleepNeedSource = Self.source(for: value, stored: need.value, storedSource: need.source)
        }
    }

    /// A chosen value equal to the stored one keeps the stored source (P11); any other is chosen on this iPhone.
    private static func source(for value: Int, stored: Int?, storedSource: String) -> String {
        value == stored && storedSource != ProfileSource.default ? storedSource : ProfileSource.iphone
    }

    // MARK: Sub-step state

    /// The row the YEAR OF BIRTH sub-step opens on; nil when no row applies yet.
    public var yearChoice: ProfileYearChoice? {
        guard let birthYear else { return stored.fitbitAge == nil ? nil : .fitbit }
        if birthYearSource == ProfileSource.appleHealth, health?.birthYear == birthYear { return .appleHealth }
        return .chosen(birthYear)
    }

    public var maxChoice: ProfileMaxChoice { maxHrOverride.map(ProfileMaxChoice.measured) ?? .estimate }

    public var sleepChoice: ProfileSleepChoice {
        sleepNeedSource == ProfileSource.default ? .hostDefault : .own(sleepNeed)
    }

    // MARK: Wheels (bounded by the host's range, §4.4)

    /// The host's write range, newest first, plus a stored year outside it (lead review 2026-12-02, answer 2).
    public var yearWheel: [Int] {
        let range = stored.birthYear
        return Self.values(range.min...range.max, keeping: stored.birthYear.value).reversed()
    }

    /// The stored year, else the Apple Health year, else the middle of the range.
    public var yearWheelStart: Int {
        let range = stored.birthYear
        return Self.nearest(stored.birthYear.value ?? health?.birthYear ?? Self.middle(range.min, range.max), in: yearWheel)
    }

    public var maxWheel: [Int] {
        let range = stored.maxHrOverrideBpm
        return Self.values(range.min...range.max, keeping: stored.maxHrOverrideBpm.value)
    }

    /// The stored override, else the host's maximum, else the middle of the range.
    public var maxWheelStart: Int {
        let range = stored.maxHrOverrideBpm
        let current = stored.maxHrOverrideBpm.value ?? stored.maxHr.value.map { Int($0.rounded()) }
        return Self.nearest(current ?? Self.middle(range.min, range.max), in: maxWheel)
    }

    /// The host's range in `sleepStep` steps, plus the stored value when it is off that grid.
    public var sleepWheel: [Int] {
        let need = stored.sleepBaseNeedMinutes
        var values = Array(stride(from: need.min, through: need.max, by: Self.sleepStep))
        if !values.contains(need.value) { values.append(need.value); values.sort() }
        return values
    }

    public var sleepWheelStart: Int { Self.nearest(sleepNeed, in: sleepWheel) }

    private static func values(_ range: ClosedRange<Int>, keeping stored: Int?) -> [Int] {
        var values = Array(range)
        if let stored, !range.contains(stored) { values.append(stored); values.sort() }
        return values
    }

    private static func middle(_ low: Int, _ high: Int) -> Int { low + (high - low) / 2 }

    private static func nearest(_ value: Int, in values: [Int]) -> Int {
        values.min { abs($0 - value) < abs($1 - value) } ?? value
    }

    // MARK: Request

    public func request() -> ProfileRequest {
        ProfileRequest(
            sex: sex, birthYear: birthYear, maxHrOverrideBpm: maxHrOverride, sleepBaseNeedMinutes: sleepNeed,
            sources: .init(sex: sexSource, birthYear: birthYearSource, maxHrOverrideBpm: maxHrOverrideSource, sleepBaseNeedMinutes: sleepNeedSource)
        )
    }
}
