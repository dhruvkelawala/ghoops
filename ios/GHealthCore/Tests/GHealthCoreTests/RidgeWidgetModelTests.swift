import Foundation
import Testing
@testable import GHealthCore

/// widgets-redesign-spec §4.5 and §12: one test per state row, plus the listed edge cases.
@Suite struct RidgeWidgetModelTests {
    private let clock = ISO8601DateFormatter()
    private func at(_ text: String) -> Date { clock.date(from: text)! }

    private func cached(_ name: String = "preview/snapshot_fresh.json", age: TimeInterval = 0,
                        edit: (inout Snapshot) -> Void = { _ in }) throws -> CachedSnapshot {
        var snapshot: Snapshot = try fixture(name)
        edit(&snapshot)
        return CachedSnapshot(snapshot: snapshot, meta: SnapshotMeta(fetchedAt: snapshot.generatedAt.addingTimeInterval(-age),
                                                                     serverURL: "https://fixture.invalid:8787"))
    }

    private func fresh(_ edit: (inout Snapshot) -> Void = { _ in }) throws -> RidgeWidgetModel {
        let cached = try cached(edit: edit)
        return RidgeWidgetModel(cached: cached, paired: true, now: cached.snapshot.generatedAt)
    }

    @Test func freshShowsEveryValueOverTheStagedRidge() throws {
        let model = try fresh()
        #expect(model.state == .fresh)
        #expect(!model.greyArt && model.night != nil && model.sheen && !model.dimmed)
        #expect(model.artDate == "2026-03-10")
        #expect(model.message == nil)
        #expect(model.scores.map(\.score) == [.sleep, .recovery, .strain])
        #expect(model.scores.map(\.text) == ["93%", "73%", "12.8"])
        #expect(model.scores.map(\.label) == ["SLEEP", "RECOVERY", "STRAIN"])
        #expect(model.line(.sleep).fraction == 0.93)
        #expect(abs(model.line(.strain).fraction! - 12.8 / 21) < 1e-9)
        #expect(model.line(.recovery).band == .high)
        #expect(model.line(.sleep).spoken == "Sleep, 93%")
        #expect(model.scores.allSatisfy { $0.qualifier == nil })
        #expect(model.line(.strain).spoken == "Strain, 12.8, so far")
        #expect(model.lastNight == "23:12 – 06:29")
        #expect(model.bedtime == "23:12" && model.wake == "06:29")
        #expect(model.scores.map(\.number) == ["93", "73", "12.8"])
        #expect(model.stages == model.night)
        #expect(model.asleep == "6:55 asleep")
        #expect(model.bedBy == "22:19")
        #expect(model.corner == .data("14:08 · 64%"))
        #expect(model.spokenSuffix == "")
    }

    @Test func oneMissingValueDashesOnlyThatScore() throws {
        let model = try fresh {
            $0.day.recovery.value = nil
            $0.day.recovery.calibrating = true
        }
        #expect(model.state == .fresh && !model.greyArt)
        #expect(model.line(.recovery).text == "—")
        #expect(model.line(.recovery).fraction == nil)
        #expect(model.line(.recovery).spoken == "Recovery, —")
        #expect(model.line(.recovery).qualifier == nil)
        #expect(model.line(.sleep).text == "93%" && model.line(.strain).text == "12.8")
    }

    @Test func calibratingShowsVisuallyWhilePartialDataStaysInVoiceOver() throws {
        let model = try fresh {
            $0.day.recovery.value = 80
            $0.day.recovery.calibrating = true
            $0.day.strain.confidence = .low
        }
        #expect(model.scores.map(\.qualifier) == [nil, "Calibrating", nil])
        #expect(model.line(.recovery).spoken == "Recovery, 80%, calibrating")
        #expect(model.line(.strain).spoken == "Strain, 12.8, low data, so far")
        let closed = try fresh {
            $0.day.strain.confidence = .low
            $0.day.strain.status = .ok
            $0.day.strain.value = 0.2
        }
        #expect(closed.line(.strain).qualifier == nil)
        #expect(closed.line(.strain).spoken == "Strain, 0.2, low data")
        let partial = try fresh {
            $0.day.recovery.components?.optionalMissing = ["skin_temperature"]
            $0.day.strain.confidence = .medium
            $0.day.strain.hrCoverage = 0.72
        }
        #expect(partial.scores.allSatisfy { $0.qualifier == nil })
        #expect(partial.line(.recovery).spoken == "Recovery, 73%, no skin temp")
        #expect(partial.line(.strain).spoken == "Strain, 12.8, based on 72%, so far")
        #expect(partial.inlineSpoken == "Sleep, 93%. Recovery, 73%, no skin temp. Strain, 12.8, based on 72%, so far")
        let missing = try fresh {
            $0.day.strain.confidence = .low
            $0.day.strain.value = nil
        }
        #expect(missing.line(.strain).qualifier == nil)
        #expect(missing.line(.strain).spoken == "Strain, —")
    }

    @Test func inlineReadsEachQualifierAndTheStaleTimeOnce() throws {
        let cached = try cached("preview/snapshot_stale.json", age: 6 * 3600) {
            $0.day.recovery.value = 80
            $0.day.recovery.calibrating = true
            $0.day.strain.confidence = .low
        }
        let model = ReportingZone(cached.snapshot.timezone).withValue {
            RidgeWidgetModel(cached: cached, paired: true, now: cached.snapshot.generatedAt)
        }
        #expect(model.line(.recovery).spoken == "Recovery, 80%, calibrating, as of 14:08")
        #expect(model.inlineSpoken == "Sleep, 93%. Recovery, 80%, calibrating. Strain, 12.8, low data, so far, as of 14:08")
    }

    @Test func staleDimsValuesOverTheGreyRidgeWithTheAge() throws {
        let cached = try cached("preview/snapshot_stale.json", age: 6 * 3600)
        let model = RidgeWidgetModel(cached: cached, paired: true, now: cached.snapshot.generatedAt)
        #expect(model.state == .stale)
        #expect(model.greyArt && model.night == nil && !model.sheen && model.dimmed)
        #expect(model.stages != nil)
        #expect(model.corner == .stale("6h"))
        #expect(model.line(.sleep).text == "93%")
        #expect(model.line(.sleep).spoken == "Sleep, 93%, as of 14:08")
    }

    @Test func staleAfterAPossibleWakeNamesTheScoresDay() throws {
        let cached = try cached { snapshot in
            snapshot.generatedAt = self.at("2026-03-11T00:10:00Z")
            snapshot.freshness.collectedAt = self.at("2026-03-11T00:05:00Z")
            snapshot.freshness.deviceLastSyncAt = self.at("2026-03-11T00:00:00Z")
        }
        let model = RidgeWidgetModel(cached: cached, paired: true, now: at("2026-03-11T05:00:00Z"))
        #expect(model.state == .staleAfterWake)
        #expect(model.greyArt && model.dimmed && !model.sheen)
        #expect(model.corner == .stale("Tue 10"))
        #expect(model.line(.recovery).spoken == "Recovery, 73%, from Tuesday 10 March")
    }

    @Test func noDataShowsDashesAndNoWeek() {
        let model = RidgeWidgetModel(cached: nil, paired: true, now: at("2026-03-10T14:30:00Z"))
        #expect(model.state == .noData)
        #expect(model.greyArt && !model.sheen && !model.dimmed)
        #expect(model.message == "No data yet")
        #expect(model.scores.allSatisfy { $0.text == "—" && $0.number == "—" && $0.fraction == nil })
        #expect(model.scores.allSatisfy { $0.qualifier == nil })
        #expect(model.week.isEmpty)
        #expect(model.corner == .noData)
        #expect(model.lastNight == "—" && model.bedBy == "—" && model.asleep == nil && model.hrv.text == "—")
    }

    @Test func unpairedShowsOnlyThePairingMessage() throws {
        let model = RidgeWidgetModel(cached: try cached(), paired: false, now: at("2026-03-10T14:30:00Z"))
        #expect(model.state == .unpaired)
        #expect(model.greyArt && !model.sheen)
        #expect(model.message == "Open ghoops to pair")
        #expect(model.scores.allSatisfy { $0.value == nil && $0.qualifier == nil })
        #expect(model.corner == .none)
    }

    @Test func placeholderIsGreyAndEmpty() {
        let model = RidgeWidgetModel.placeholder(now: at("2026-03-10T14:30:00Z"))
        #expect(model.state == .placeholder && model.greyArt && !model.sheen)
        #expect(model.message == nil && model.corner == .none)
        #expect(model.scores.count == 3 && model.scores.allSatisfy { $0.qualifier == nil })
    }

    @Test func aFreshNightWithoutStagesDrawsGreyAtFullStrength() throws {
        let model = try fresh { $0.sleep.session?.type = "CLASSIC" }
        #expect(model.state == .fresh)
        #expect(model.greyArt && model.night == nil)
        #expect(!model.dimmed)
    }

    @Test func aMissingRecoveryBandLeavesTheColourToTheView() throws {
        let model = try fresh { $0.day.recovery.band = nil }
        #expect(model.line(.recovery).band == nil)
        #expect(model.line(.recovery).text == "73%")
    }

    @Test func sevenNightsEndAtTheDefaultDateWithAGap() throws {
        let model = try fresh()
        #expect(model.week.map(\.date) == ["2026-03-04", "2026-03-05", "2026-03-06", "2026-03-07", "2026-03-08", "2026-03-09", "2026-03-10"])
        #expect(model.week.map(\.fraction) == [0.96, nil, 0.89, 0.94, 0.90, 0.92, 0.93])
        #expect(model.week.map(\.initial) == ["W", "T", "F", "S", "S", "M", "T"])
        #expect(model.week.map(\.isToday) == [false, false, false, false, false, false, true])
    }

    @Test func bedByHidesAfterTheWakeTarget() throws {
        let cached = try cached()
        let before = RidgeWidgetModel(cached: cached, paired: true, now: at("2026-03-11T07:06:00Z"))
        #expect(before.bedBy == "22:19")
        let after = RidgeWidgetModel(cached: cached, paired: true, now: at("2026-03-11T07:07:00Z"))
        #expect(after.bedBy == "—")
        #expect(try fresh { $0.day.sleepPlan?.status = .unavailable }.bedBy == "—")
    }

    @Test func hrvAvailableWithinItsRange() throws {
        let hrv = try fresh().hrv
        #expect(hrv.text == "56" && hrv.hasValue)
        #expect(hrv.position == .within)
        #expect(hrv.chip == "\(GoopFormat.number(47.1)) – \(GoopFormat.number(57.6))")
        #expect(!hrv.attention)
        #expect(hrv.spoken.hasPrefix("HRV, 56 milliseconds, within typical range"))
    }

    @Test func hrvMissingOrBuilding() throws {
        let missing = try fresh { snapshot in
            snapshot.day.vitals.metrics.hrvRmssd.value = nil
            snapshot.day.vitals.metrics.hrvRmssd.status = .missing
        }.hrv
        #expect(missing.text == "—" && !missing.hasValue && missing.position == nil)
        #expect(missing.chip == ReasonText.metric(.missing))
        let building = try fresh { $0.day.vitals.metrics.hrvRmssd.rangeLow = nil }.hrv
        #expect(building.text == "56" && building.position == nil && building.chip == "Building baseline")
    }

    @Test func asleepMinutesReadAsHoursAndMinutes() throws {
        #expect(try fresh { $0.day.sleep.asleepMinutes = 61 }.asleep == "1:01 asleep")
        #expect(try fresh { $0.day.sleep.asleepMinutes = nil }.asleep == nil)
        #expect(try fresh { $0.day.sleep.bedtime = nil }.lastNight == "—")
    }

    @Test func batteryLeavesTheCornerWhenTheBandStatusIsNotOK() throws {
        let model = try fresh { $0.status.device.status = "unavailable" }
        #expect(model.corner == .data("14:08"))
    }
}
