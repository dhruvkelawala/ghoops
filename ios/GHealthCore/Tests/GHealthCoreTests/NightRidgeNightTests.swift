import Foundation
import Testing
@testable import GHealthCore

@Suite struct NightRidgeNightTests {
    private func sleep(_ edit: (inout Sleep) -> Void = { _ in }) throws -> Sleep {
        var sleep: Sleep = try fixture("sleep_full.json")
        edit(&sleep)
        return sleep
    }

    @Test func stagedSleepGivesItsStagesAsHeights() throws {
        let sleep = try sleep()
        let night = try #require(NightRidgeNight(sleep: sleep))
        let chart = try #require(sleep.hypnogram)
        #expect(night.duration == chart.end.timeIntervalSince(chart.start))
        #expect(night.stages.count == chart.segments.count)
        let first = try #require(chart.segments.first)
        #expect(night.stages[0].start == first.start.timeIntervalSince(chart.start))
        let heights = Dictionary(zip(chart.segments.map(\.stage), night.stages.map(\.height)), uniquingKeysWith: { first, _ in first })
        #expect(heights["awake"] == 0)
        #expect(heights["deep"] == 1)
        #expect(heights["rem"]! < heights["light"]! && heights["light"]! < heights["deep"]!)
    }

    @Test func classicSleepGivesNil() throws {
        #expect(NightRidgeNight(sleep: try sleep { $0.session?.type = "CLASSIC" }) == nil)
        #expect(NightRidgeNight(sleep: try sleep { $0.session?.type = "classic" }) == nil)
    }

    @Test func aNightWithoutNonAwakeStagesGivesNil() throws {
        let awake = try sleep { sleep in
            let segments = sleep.hypnogram?.segments ?? []
            sleep.hypnogram?.segments = segments.map { SleepSegment(start: $0.start, end: $0.end, stage: "awake") }
        }
        #expect(NightRidgeNight(sleep: awake) == nil)
    }

    @Test func aNapOrMissingChartGivesNil() throws {
        #expect(NightRidgeNight(sleep: try sleep { $0.session?.mainSleep = false }) == nil)
        #expect(NightRidgeNight(sleep: try sleep { $0.hypnogram = nil }) == nil)
        #expect(NightRidgeNight(sleep: try sleep { $0.session = nil }) == nil)
    }
}
