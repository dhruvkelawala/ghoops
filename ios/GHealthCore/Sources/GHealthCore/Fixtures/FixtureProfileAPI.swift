#if DEBUG
import Foundation

/// The fixture host's `PUT /v2/profile`. It checks a body the way the host does, applies it to the snapshot's
/// `status.profile` and answers with the rebuilt profile (onboarding-spec §3.4). `-GHealthProfileSave offline|timeout|reject-<field>`
/// makes it fail.
public actor FixtureProfileAPI: ProfileAPI {
    public enum Mode: Sendable, Equatable {
        case answer, offline, timedOut
        /// Answers 400 with `Invalid profile field: <field>.`, whatever the body.
        case reject(String)

        public init?(argument: String) {
            switch argument {
            case "answer": self = .answer
            case "offline": self = .offline
            case "timeout": self = .timedOut
            default:
                guard argument.hasPrefix("reject-") else { return nil }
                self = .reject(String(argument.dropFirst("reject-".count)))
            }
        }
    }

    public private(set) var profile: Profile
    public private(set) var requests: [ProfileRequest] = []
    public private(set) var mode: Mode
    private let now: Date
    private let year: Int

    /// `defaultDate` is the snapshot's `default_date`; its year is the engine's year for ages.
    public init(profile: Profile, now: Date, defaultDate: String, mode: Mode = .answer) {
        self.profile = profile
        self.now = now
        self.mode = mode
        year = Int(defaultDate.prefix(4)) ?? 0
    }

    public func setMode(_ mode: Mode) { self.mode = mode }

    public func put(profile body: ProfileRequest) async throws -> Profile {
        requests.append(body)
        switch mode {
        case .offline: throw ClientError.offline
        case .timedOut: throw ClientError.timedOut
        case .reject(let field): throw ProfileRejection(message: "Invalid profile field: \(field).")
        case .answer: break
        }
        if let field = invalidField(body) { throw ProfileRejection(field: field) }
        apply(body)
        return profile
    }

    private func invalidField(_ body: ProfileRequest) -> ProfileField? {
        if let sex = body.sex, !profile.sex.options.contains(sex) { return .sex }
        if let year = body.birthYear, !(profile.birthYear.min...profile.birthYear.max).contains(year), year != profile.birthYear.value { return .birthYear }
        if let bpm = body.maxHrOverrideBpm, !(profile.maxHrOverrideBpm.min...profile.maxHrOverrideBpm.max).contains(bpm) { return .maxHrOverrideBpm }
        let need = profile.sleepBaseNeedMinutes
        if !(need.min...need.max).contains(body.sleepBaseNeedMinutes) { return .sleepBaseNeedMinutes }
        return nil
    }

    private func apply(_ body: ProfileRequest) {
        profile.sex.value = body.sex
        profile.sex.source = body.sources.sex
        let trimp = profile.trimpProfile
        if let sex = body.sex, let picked = trimp.options.first(where: { $0.population == sex }) {
            profile.trimpProfile.value = picked.id
            profile.trimpProfile.from = "sex"
        } else {
            profile.trimpProfile.value = trimp.fallback
            profile.trimpProfile.from = trimp.fallback == trimp.default ? "default" : "config"
        }
        profile.birthYear.value = body.birthYear
        profile.birthYear.source = body.sources.birthYear
        profile.maxHrOverrideBpm.value = body.maxHrOverrideBpm
        profile.maxHrOverrideBpm.source = body.sources.maxHrOverrideBpm
        profile.sleepBaseNeedMinutes.value = body.sleepBaseNeedMinutes
        profile.sleepBaseNeedMinutes.source = body.sources.sleepBaseNeedMinutes

        if let birthYear = body.birthYear, year - birthYear >= 1 {
            profile.age = .init(value: year - birthYear, source: "birth_year")
        } else if let fitbit = profile.fitbitAge {
            profile.age = .init(value: fitbit, source: "fitbit_profile")
        } else {
            profile.age = .init(value: nil, source: nil)
        }
        if let age = profile.age.value {
            // The fixture host's copy of scores.md §3.3's age estimate, so a saved year answers like the real host.
            profile.maxHrEstimate = .init(value: (208 - 0.7 * Double(age)).rounded(),
                                          source: profile.age.source == "birth_year" ? "age_predicted_birth_year" : "age_predicted_profile")
        } else if profile.maxHrEstimate.source?.hasPrefix("age_predicted") == true {
            profile.maxHrEstimate = .init(value: nil, source: nil)
        }
        profile.maxHr = body.maxHrOverrideBpm.map { .init(value: Double($0), source: "override") } ?? profile.maxHrEstimate
        profile.confirmedAt = now
    }
}
#endif
