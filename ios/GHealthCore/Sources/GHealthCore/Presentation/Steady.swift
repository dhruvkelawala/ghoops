import Foundation

public enum Steady {
    public static func direction(value: Double?, reference: Double?, steady: Double?, scale: String?) -> ComparisonDirection? {
        guard let value, value.isFinite, let reference, reference.isFinite,
              let steady, steady.isFinite, steady >= 0 else { return nil }
        switch scale {
        case "linear":
            if value > reference + steady { return .up }
            if value < reference - steady { return .down }
        case "ratio":
            guard value > 0, reference > 0 else { return nil }
            let difference = log(value / reference)
            if difference > steady { return .up }
            if difference < -steady { return .down }
        default:
            return nil
        }
        return .equal
    }
}
