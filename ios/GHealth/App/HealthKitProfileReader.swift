import HealthKit
import GHealthCore

/// Reads date of birth and biological sex once, when the person taps FILL FROM APPLE HEALTH (onboarding-spec §4.9).
/// It asks to read only those two characteristics and writes nothing. Denied access reads as no data (P6).
struct HealthKitProfileReader: HealthProfileReader {
    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func read() async -> HealthProfileRead {
        guard isAvailable else { return .nothing }
        let store = HKHealthStore()
        let types: Set<HKObjectType> = [HKCharacteristicType(.dateOfBirth), HKCharacteristicType(.biologicalSex)]
        do { try await store.requestAuthorization(toShare: [], read: types) } catch { return .nothing }
        let year = (try? store.dateOfBirthComponents())?.year
        let sex: HealthSex? = switch (try? store.biologicalSex())?.biologicalSex {
        case .female?: .female
        case .male?: .male
        case .other?: .other
        default: nil
        }
        return HealthProfileRead(sex: sex, birthYear: year)
    }
}
