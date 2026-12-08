import Foundation
import Testing
@testable import GHealthCore

/// widgets-redesign-spec §7 and §12: the Live Activity's heart-rate trail and its payload budget.
@Suite struct HRTrailTests {
    private let now = Date(timeIntervalSince1970: 1_773_150_000)

    private func session(minutesAgo: Double = 20) -> ActivitySession {
        ActivitySession(sport: .all[4], now: now.addingTimeInterval(-minutesAgo * 60), id: "trail")
    }

    @Test func fortyEightBinsOldestFirstEndingNow() {
        let samples = [HeartRateSample(t: now.addingTimeInterval(-959), bpm: 100), HeartRateSample(t: now.addingTimeInterval(-1), bpm: 150)]
        let bins = HRTrail.bins(samples: samples, now: now)
        #expect(bins.count == 48)
        #expect(bins.first == 100)
        #expect(bins.last == 150)
        #expect(bins.dropFirst().dropLast().allSatisfy { $0 == nil })
    }

    @Test func aBinHoldsTheRoundedMeanOfItsSamples() {
        let samples = [140.0, 141, 141].enumerated().map { HeartRateSample(t: now.addingTimeInterval(-19 + Double($0.offset) * 5), bpm: $0.element) }
        #expect(HRTrail.bins(samples: samples, now: now).last == 141)
        let half = [140.0, 141].enumerated().map { HeartRateSample(t: now.addingTimeInterval(-15 + Double($0.offset) * 5), bpm: $0.element) }
        #expect(HRTrail.bins(samples: half, now: now).last == 141)
    }

    @Test func anEmptyBinIsNilAndOldReadingsAreDropped() {
        let samples = [HeartRateSample(t: now.addingTimeInterval(-961), bpm: 120), HeartRateSample(t: now.addingTimeInterval(-30), bpm: 130)]
        let bins = HRTrail.bins(samples: samples, now: now)
        #expect(bins.compactMap { $0 } == [130])
        #expect(bins[46] == 130 && bins[47] == nil)
    }

    @Test func aPauseGivesNilBins() {
        var session = session()
        for second in stride(from: 1_200.0, through: 0, by: -5) { session.append(.init(t: now.addingTimeInterval(-second), bpm: 140)) }
        session.pause(at: now.addingTimeInterval(-300))
        session.resume(at: now.addingTimeInterval(-100))
        let state = ActivityContentState(session: session, estimate: nil, now: now)
        let trail = try! #require(state.hrTrail)
        #expect(trail.count == 48)
        #expect(trail[33...42].allSatisfy { $0 == nil })
        #expect(trail[32] == 140 && trail[43] == 140)
    }

    @Test func anEndedSessionHasNoTrail() {
        var session = session()
        session.append(.init(t: now.addingTimeInterval(-10), bpm: 140))
        session.finish(at: now)
        let state = ActivityContentState(session: session, estimate: nil, now: now)
        #expect(state.hrTrail == nil && state.hrTrailZones == nil)
    }

    @Test func zonesMatchTheEngineForEachBinWithTheHostsConstants() throws {
        var session = session()
        let bpms: [Double] = [95, 112, 128, 146, 163, 181]
        for (index, bpm) in bpms.enumerated() { session.append(.init(t: now.addingTimeInterval(Double(index - bpms.count) * 20 + 1), bpm: bpm)) }
        let estimator = LiveEstimator(restingHR: 56, maximumHR: 187, model: try engineConstants().strain)
        let estimate = estimator.estimate(session, now: now)
        let state = ActivityContentState(session: session, estimate: estimate, now: now)
        let trail = try #require(state.hrTrail)
        let zones = try #require(state.hrTrailZones)
        for (bpm, zone) in zip(trail, zones) {
            #expect(zone == bpm.flatMap { estimator.zone(bpm: Double($0)) })
        }
        #expect(Set(zones.compactMap { $0 }).count > 3)
        let without = ActivityContentState(session: session, estimate: LiveEstimator(restingHR: nil, maximumHR: nil, model: nil).estimate(session, now: now), now: now)
        #expect(without.hrTrail == trail)
        #expect(try #require(without.hrTrailZones).allSatisfy { $0 == nil })
    }

    @Test func contentWithoutTheTrailKeysStillDecodes() throws {
        let old = Data(#"{"bpm":150,"zone":3,"pausedTotal":0,"isPaused":false,"hrState":"live"}"#.utf8)
        let state = try JSONDecoder().decode(ActivityContentState.self, from: old)
        #expect(state.bpm == 150 && state.hrTrail == nil && state.hrTrailZones == nil)
    }

    /// The attributes ActivityKit sends beside the content state (`GoopActivityAttributes` in ios/Shared).
    private struct Attributes: Encodable {
        var id: String
        var exerciseType: String
        var displayName: String
        var start: Date
    }

    @Test func theWorstCasePayloadFitsHalfOfApplesCap() throws {
        let longest = try #require(ActivitySport.all.max { $0.name.count < $1.name.count })
        let attributes = Attributes(id: UUID().uuidString.lowercased(), exerciseType: ActivitySport.all.map(\.id).max { $0.count < $1.count }!,
                                    displayName: longest.name, start: now)
        var state = ActivityContentState(session: session(), estimate: nil, now: now)
        state.bpm = 188; state.zone = 5; state.strainEstimate = 20.9; state.avgHR = 176
        state.pausedTotal = 86_399.5; state.isPaused = true; state.hrState = ActivityHRState.reconnecting.rawValue
        state.elapsed = 43_199.5; state.dayStrain = 20.9; state.targetLow = 18.7; state.targetHigh = 20.4
        state.targetWithin = false; state.endedAt = now; state.hostName = String(repeating: "W", count: 40)
        state.hrTrail = Array(repeating: 188, count: HRTrail.count)
        state.hrTrailZones = Array(repeating: 5, count: HRTrail.count)
        let digits = try JSONEncoder().encode(attributes).count + JSONEncoder().encode(state).count
        state.hrTrail = Array(repeating: nil, count: HRTrail.count)
        state.hrTrailZones = Array(repeating: nil, count: HRTrail.count)
        let nulls = try JSONEncoder().encode(attributes).count + JSONEncoder().encode(state).count
        print("Live Activity worst-case payload: \(digits) bytes with three-digit bins, \(nulls) bytes with empty bins")
        #expect(max(digits, nulls) <= 2_048)
    }
}
