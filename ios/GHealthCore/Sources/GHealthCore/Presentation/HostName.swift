import Foundation

/// The name the app uses for the ghoops host it is paired with (host-name-spec §5.1, D9).
public struct HostName: Sendable, Hashable, Codable {
    /// Trimmed and never empty; nil when no name is known.
    public let name: String?

    public init(_ raw: String?) {
        let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        name = trimmed.isEmpty ? nil : trimmed
    }

    /// A name stored at pairing. Older hosts and the legacy record migration store `Mac` when they know nothing.
    public static func pairing(_ raw: String?) -> HostName {
        let host = HostName(raw)
        return host.name == "Mac" ? .unknown : host // goop-lint: allow macword: the value older hosts stored when they knew no name (host-name-spec D9)
    }

    /// The cached snapshot's name, then the pairing record's, then none.
    public static func current(status: Status?, pairingName: String?) -> HostName {
        let reported = HostName(status?.server.hostName)
        return reported.name == nil ? pairing(pairingName) : reported
    }

    public static let unknown = HostName(nil)

    /// For use mid-sentence.
    public var phrase: String { name ?? "your ghoops host" }
    /// For use at the start of a sentence.
    public var subject: String { name ?? "Your ghoops host" }
}
