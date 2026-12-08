import Foundation

public struct TimezoneResponse: Codable, Sendable {
    public var schemaVersion: Int
    public var kind: String
    public var source: String
    public var generatedAt: Date
    public var timezone: String?
    public var providerTimezone: String?
    public var zonesMatch: Bool?
    public var storePresent: Bool
    public var changed: Bool?
    public var syntheticFixture: Bool?
}
