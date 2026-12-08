import Foundation

/// Apple Health's biological sex, as far as the profile cares (onboarding-spec §4.9).
public enum HealthSex: Sendable, Equatable { case female, male, other }

/// What one Apple Health read found. Only `female` or `male` and a year of birth count; everything else is "not found".
/// The phone keeps this in the open draft only (§4.9).
public struct HealthProfileRead: Sendable, Equatable {
    /// `female` or `male`, as the host spells them, or nil.
    public let sex: String?
    public let birthYear: Int?

    public init(sex: HealthSex?, birthYear: Int?) {
        switch sex {
        case .female: self.sex = "female"
        case .male: self.sex = "male"
        case .other, nil: self.sex = nil
        }
        self.birthYear = birthYear
    }

    public static let nothing = HealthProfileRead(sex: nil, birthYear: nil)
    public var isEmpty: Bool { sex == nil && birthYear == nil }
}

/// Reads date of birth and biological sex once, when the person taps FILL FROM APPLE HEALTH.
/// The app target holds the HealthKit implementation; Debug builds can swap in `FixtureHealthProfileReader`.
public protocol HealthProfileReader: Sendable {
    /// `HKHealthStore.isHealthDataAvailable()`.
    var isAvailable: Bool { get }
    /// A denied permission, a thrown error and an empty field all come back as not found (P6).
    func read() async -> HealthProfileRead
}
