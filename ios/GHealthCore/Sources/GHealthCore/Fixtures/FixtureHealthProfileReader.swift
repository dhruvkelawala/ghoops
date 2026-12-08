#if DEBUG
import Foundation

/// `-GHealthAppleHealth female|male|other|empty|unavailable` (onboarding-spec §4.9). The year of birth is the synthetic 1991.
public struct FixtureHealthProfileReader: HealthProfileReader {
    public enum Kind: String, Sendable, CaseIterable { case female, male, other, empty, unavailable }
    public static let birthYear = 1991
    public let kind: Kind
    public init(_ kind: Kind) { self.kind = kind }

    public var isAvailable: Bool { kind != .unavailable }

    public func read() async -> HealthProfileRead {
        switch kind {
        case .female: HealthProfileRead(sex: .female, birthYear: Self.birthYear)
        case .male: HealthProfileRead(sex: .male, birthYear: Self.birthYear)
        case .other: HealthProfileRead(sex: .other, birthYear: Self.birthYear)
        case .empty, .unavailable: .nothing
        }
    }
}
#endif
