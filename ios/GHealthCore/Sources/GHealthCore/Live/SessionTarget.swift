import Foundation

public enum TargetCrossing: String, Codable, Sendable {
    case unknown, armed, inactive, fired
}

public struct SessionTarget: Codable, Sendable {
    public let cycleDate: String
    public let baseTrimp: Double?
    public let baseSyncedAt: Date?
    public let low: Double
    public let high: Double
    public private(set) var crossing: TargetCrossing = .unknown

    init(cycleDate: String, baseTrimp: Double?, baseSyncedAt: Date? = nil, low: Double, high: Double) {
        self.cycleDate = cycleDate
        self.baseTrimp = baseTrimp
        self.baseSyncedAt = baseSyncedAt
        self.low = low
        self.high = high
    }

    public static func make(day: Day, sessionStart: Date) -> SessionTarget? {
        guard day.isCurrentCycle, day.cycle.start <= sessionStart,
              let target = day.strainTarget, target.status == .ok,
              let low = target.low, let high = target.high else { return nil }
        let sync = day.freshness.deviceSyncSource == "scope_missing" ? nil : day.freshness.deviceLastSyncAt
        let baseSyncedAt = sync.map { sync in day.strain.coverageUntil.map { min($0, sync) } ?? sync }
        return SessionTarget(cycleDate: day.date,
                             baseTrimp: day.strain.trimp ?? (day.strain.reason == .noHeartRate ? 0 : nil),
                             baseSyncedAt: baseSyncedAt,
                             low: low, high: high)
    }

    public func syncNote(sessionStart: Date) -> String {
        let note = "From your band's last sync"
        guard let baseSyncedAt else { return note }
        let time = GoopFormat.time(baseSyncedAt)
        if GoopFormat.dateKey(baseSyncedAt) == GoopFormat.dateKey(sessionStart) {
            return "\(note) at \(time)"
        }
        return "\(note), \(GoopFormat.weekdayShort(baseSyncedAt)) \(time)"
    }

    public func projected(liveTrimp: Double?, scale: StrainScale?) -> Double? {
        guard let baseTrimp, let liveTrimp, let scale else { return nil }
        return StrainMath.strain(trimp: baseTrimp + liveTrimp, scale: scale)
    }

    public mutating func update(projected: Double?) -> Bool {
        guard let projected else { return false }
        switch crossing {
        case .unknown:
            crossing = projected < low ? .armed : .inactive
        case .armed where projected >= low:
            crossing = projected <= high ? .fired : .inactive
            return crossing == .fired
        default: break
        }
        return false
    }
}
