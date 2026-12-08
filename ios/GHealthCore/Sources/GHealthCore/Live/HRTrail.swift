import Foundation

/// The recent heart rate the Live Activity draws as a trail (widgets-redesign-spec §7.1).
/// The bin count and width are drawing choices, not engine numbers.
public enum HRTrail {
    public static let count = 48
    public static let width: TimeInterval = 20

    /// The bins end at `now`, oldest first. Bin `i` covers `[now − (count − i) × width, now − (count − 1 − i) × width)`
    /// and holds the rounded mean bpm of its active samples, or nil when none arrived. A sample at `now` joins the last bin.
    public static func bins(samples: [HeartRateSample], now: Date, count: Int = count, width: TimeInterval = width,
                            isActive: (Date) -> Bool = { _ in true }) -> [Int?] {
        guard count > 0, width > 0 else { return [] }
        let start = now.addingTimeInterval(-Double(count) * width)
        var sums = Array(repeating: 0.0, count: count)
        var counts = Array(repeating: 0, count: count)
        for sample in samples where sample.t >= start && sample.t <= now && isActive(sample.t) {
            let index = min(count - 1, Int(sample.t.timeIntervalSince(start) / width))
            sums[index] += sample.bpm
            counts[index] += 1
        }
        return zip(sums, counts).map { sum, number in number == 0 ? nil : Int((sum / Double(number)).rounded()) }
    }

    /// Each present bin's zone from the host's resting HR, maximum HR and zone floors; all nil without them.
    public static func zones(_ bins: [Int?], inputs: LiveEstimate.ZoneInputs?) -> [Int?] {
        bins.map { bpm in
            guard let bpm, let inputs else { return nil }
            return StrainMath.zone(bpm: Double(bpm), rest: inputs.rest, maximum: inputs.maximum, zones: inputs.floors)
        }
    }
}
