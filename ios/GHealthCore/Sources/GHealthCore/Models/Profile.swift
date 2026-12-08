import Foundation

public struct ProfileResponse: Codable, Sendable {
    public var schemaVersion: Int
    public var kind: String
    public var source: String
    public var scoreVersion: String?
    public var generatedAt: Date
    public var timezone: String
    public var syntheticFixture: Bool?
    public var profile: Profile
}

public struct Profile: Codable, Sendable, Equatable {
    public var confirmedAt: Date?
    public var sex: SexChoice
    public var trimpProfile: TrimpChoice
    public var birthYear: NumberChoice
    public var fitbitAge: Int?
    public var age: Reading<Int>
    public var maxHrOverrideBpm: NumberChoice
    public var maxHr: Reading<Double>
    public var maxHrEstimate: Reading<Double>
    public var sleepBaseNeedMinutes: SleepNeed

    public struct SexChoice: Codable, Sendable, Equatable {
        public var value: String?
        public var source: String
        public var options: [String]
    }

    public struct TrimpChoice: Codable, Sendable, Equatable {
        public var value: String
        public var from: String
        public var fallback: String
        public var `default`: String
        public var options: [Option]

        public struct Option: Codable, Sendable, Equatable {
            public var id: String
            public var population: String
        }
    }

    public struct NumberChoice: Codable, Sendable, Equatable {
        public var value: Int?
        public var source: String
        public var min: Int
        public var max: Int
    }

    public struct Reading<Value: Codable & Sendable & Equatable>: Codable, Sendable, Equatable {
        public var value: Value?
        public var source: String?
    }

    public struct SleepNeed: Codable, Sendable, Equatable {
        public var value: Int
        public var source: String
        public var `default`: Int
        public var min: Int
        public var max: Int
    }
}

/// The body of `PUT /v2/profile` (onboarding-spec §3.4). Every key is sent, nulls included, and it never carries `trimp_profile`.
public struct ProfileRequest: Codable, Sendable, Equatable {
    public var sex: String?
    public var birthYear: Int?
    public var maxHrOverrideBpm: Int?
    public var sleepBaseNeedMinutes: Int
    public var sources: Sources

    public struct Sources: Codable, Sendable, Equatable {
        public var sex: String
        public var birthYear: String
        public var maxHrOverrideBpm: String
        public var sleepBaseNeedMinutes: String
        public init(sex: String, birthYear: String, maxHrOverrideBpm: String, sleepBaseNeedMinutes: String) {
            self.sex = sex; self.birthYear = birthYear; self.maxHrOverrideBpm = maxHrOverrideBpm; self.sleepBaseNeedMinutes = sleepBaseNeedMinutes
        }
    }

    public init(sex: String?, birthYear: Int?, maxHrOverrideBpm: Int?, sleepBaseNeedMinutes: Int, sources: Sources) {
        self.sex = sex; self.birthYear = birthYear; self.maxHrOverrideBpm = maxHrOverrideBpm
        self.sleepBaseNeedMinutes = sleepBaseNeedMinutes; self.sources = sources
    }

    private enum CodingKeys: String, CodingKey { case sex, birthYear, maxHrOverrideBpm, sleepBaseNeedMinutes, sources }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sex, forKey: .sex)
        try container.encode(birthYear, forKey: .birthYear)
        try container.encode(maxHrOverrideBpm, forKey: .maxHrOverrideBpm)
        try container.encode(sleepBaseNeedMinutes, forKey: .sleepBaseNeedMinutes)
        try container.encode(sources, forKey: .sources)
    }
}
