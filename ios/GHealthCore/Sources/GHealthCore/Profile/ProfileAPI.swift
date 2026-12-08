import Foundation

/// Saves the profile on the host and answers with the host's rebuilt profile (onboarding-spec §3.4).
public protocol ProfileAPI: Sendable {
    func put(profile: ProfileRequest) async throws -> Profile
}

/// A 400 from `PUT /v2/profile`. `field` is set only when the message is exactly `Invalid profile field: <field>.`
/// and names one of the four keys (P20); `body`, `sources` and anything else mark no row.
public struct ProfileRejection: Error, Sendable, Equatable {
    public let field: ProfileField?

    public init(field: ProfileField?) { self.field = field }

    public init(message: String?) {
        field = message.flatMap(Self.field(in:))
    }

    static func field(in message: String) -> ProfileField? {
        let prefix = "Invalid profile field: ", suffix = "."
        guard message.hasPrefix(prefix), message.hasSuffix(suffix), message.count > prefix.count + suffix.count else { return nil }
        return ProfileField(rawValue: String(message.dropFirst(prefix.count).dropLast(suffix.count)))
    }
}
