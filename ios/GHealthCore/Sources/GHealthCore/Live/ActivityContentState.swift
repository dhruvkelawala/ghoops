import Foundation

public struct ActivityContentState: Codable, Hashable, Sendable {
    public var bpm: Int?
    public var zone: Int?
    public var strainEstimate: Double?
    public var avgHR: Int?
    public var pausedTotal: TimeInterval
    public var isPaused: Bool
    public var hrState: String
    public var elapsed: TimeInterval?
    public var dayStrain: Double?
    public var targetLow: Double?
    public var targetHigh: Double?
    public var targetWithin: Bool?
    public var endedAt: Date?
    public var hostName: String?
    /// The last 16 minutes of heart rate, oldest first, one mean bpm per 20-s bin; nil where no reading arrived.
    public var hrTrail: [Int?]?
    /// Each bin's zone (0–5) from the host's score_constants; nil without them or without a reading.
    public var hrTrailZones: [Int?]?

    public func readout(isStale: Bool) -> LiveReadout {
        LiveReadout(bpm: bpm, zone: zone, hr: ActivityHRState(rawValue: hrState) ?? .none, isStale: isStale, ended: endedAt != nil)
    }

    public var endedNote: String? {
        guard endedAt != nil else { return nil }
        let host = HostName(hostName).phrase
        return strainEstimate == nil
            ? "Saved on your phone. Strain needs \(host)."
            : "Saved on your phone. Band Strain comes from \(host)."
    }

    public init(session: ActivitySession, estimate: LiveEstimate?, now: Date) {
        bpm = session.samples.last.map { Int($0.bpm.rounded()) }
        zone = estimate?.zone
        strainEstimate = estimate?.strain
        avgHR = estimate?.average
        isPaused = session.state == .paused
        pausedTotal = session.pausedTotal(at: isPaused ? session.pauses.last!.start : (session.end ?? now))
        hrState = session.hrState(at: now).rawValue
        elapsed = session.state == .running ? nil : session.elapsed(at: now)
        if session.state != .ended {
            let trail = HRTrail.bins(samples: session.samples, now: now, isActive: session.isActive)
            hrTrail = trail
            hrTrailZones = HRTrail.zones(trail, inputs: estimate?.zoneInputs)
        }
        if let target = session.target {
            dayStrain = target.projected(liveTrimp: estimate?.trimp, scale: estimate?.scale)
            targetLow = target.low
            targetHigh = target.high
            targetWithin = dayStrain.map { target.low <= $0 && $0 <= target.high }
        }
    }
}
