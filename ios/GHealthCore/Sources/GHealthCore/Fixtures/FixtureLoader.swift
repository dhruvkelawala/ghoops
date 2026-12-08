#if DEBUG
import Foundation

public enum FixtureSet: String, CaseIterable, Sendable {
    case parity, edit, fresh, stale, noSleep = "no_sleep", calibrating, newUser = "new_user", offline, unpaired
    case beforeSync = "before_sync", backgroundLow = "background_low", backgroundMedium = "background_medium"
    case backgroundStaleLow = "background_stale_low"
    case backgroundNoStrain = "background_no_strain"
    case backgroundNoHRV = "background_no_hrv", backgroundChangedHRV = "background_changed_hrv"
    case engineOdd = "engine_odd", engineNone = "engine_none"
    case recoveryWeights = "recovery_weights", recoveryNoWeights = "recovery_no_weights"
    case sleepUnstaged = "sleep_unstaged", sleepEdit = "sleep_edit"
    case sleepClassic = "sleep_classic", sleepUnknownStage = "sleep_unknown_stage"
    case strainSparse = "strain_sparse", strainLoad = "strain_load"
    case afterMidnight = "after_midnight"
    case farEast = "far_east"
    case honest, honestMissing = "honest_missing", honestDials = "honest_dials"
    case healthOneNight = "health_one_night", healthAttention = "health_attention"
    /// `fresh` with only the all-day resting heart rate outside its range (resting-hr-row-spec §5.3).
    case vitalsRestingUp = "vitals_resting_up"
    case hrvTrendBelow = "hrv_trend_below", hrvTrendBuilding = "hrv_trend_building", hrvTrendFewNights = "hrv_trend_few_nights"
    case journalFirst = "journal_first", journalNone = "journal_none", journalAll = "journal_all"
    case missingValues = "missing_values"
    case composite
    /// `fresh` whose store starts on its first bundled day, so a year of Trends needs no fetch (trends-year-spec, lead answers 2026-12-03).
    case trendsShort = "trends_short"
    /// The profile sheet (onboarding-spec §7 UI): `fresh`'s unconfirmed profile with Fitbit age 30; no Fitbit age and no PEAK zone;
    /// and a confirmed profile (female, 1991, sleep need chosen).
    case profileNew = "profile_new", profileNoMax = "profile_no_max", profileSet = "profile_set"
    /// `fresh` from a host built before the profile: no `status.profile`.
    case profileOlderHost = "profile_older_host"
    case vo2Estimate = "default", vo2Building = "vo2_building", vo2Google = "vo2_google", vo2NoSex = "vo2_nosex"

    /// The sets whose unconfirmed profile opens the PROFILE sheet by itself. Every other set leaves Home uncovered.
    public var opensProfile: Bool { self == .profileNew || self == .profileNoMax }
}

public struct FixtureState: Sendable {
    public let cached: CachedSnapshot?
    public let now: Date
    public let offline: Bool
}

public enum FixtureLoader {
    public static func load(_ set: FixtureSet, bundle: Bundle = .main) throws -> FixtureState {
        func body<T: Decodable>(_ name: String, _: T.Type) throws -> T {
            guard let url = bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else { throw ClientError.incompatibleVersion }
            return try JSONCoding.decoder().decode(T.self, from: Data(contentsOf: url))
        }
        if set == .unpaired || set == .beforeSync { return FixtureState(cached: nil, now: .now, offline: false) }
        let name = switch set {
        case .parity: "parity/snapshot"
        case .edit: "edits/snapshot_edited"
        case .stale, .backgroundStaleLow: "snapshot_stale"
        case .composite: "snapshot_composite"
        case .vo2Estimate: "snapshot_vo2_estimate"
        case .vo2Building, .vo2Google, .vo2NoSex: "snapshot_\(set.rawValue)"
        default: "snapshot_fresh"
        }
        var snapshot = try body(name, Snapshot.self)
        switch set {
        case .trendsShort, .vo2Estimate, .vo2Building, .vo2Google, .vo2NoSex:
            // The store-backed snapshots seed 30 rows; 6M and Y start at the oldest seeded row rather than fetching offline.
            snapshot.status.store.oldestDate = snapshot.days.days.map(\.date).min()
        case .backgroundLow, .backgroundStaleLow:
            snapshot.day.recovery.value = 21
            snapshot.day.recovery.band = .low
        case .backgroundMedium:
            snapshot.day.recovery.value = 52
            snapshot.day.recovery.band = .medium
        case .profileNew: break
        case .profileNoMax:
            snapshot.status.profile?.fitbitAge = nil
            snapshot.status.profile?.age = .init(value: nil, source: nil)
            snapshot.status.profile?.maxHr = .init(value: nil, source: nil)
            snapshot.status.profile?.maxHrEstimate = .init(value: nil, source: nil)
            noStrain(&snapshot)
        case .profileSet:
            snapshot.status.profile = try body("profile/response", ProfileResponse.self).profile
        case .profileOlderHost:
            snapshot.status.profile = nil
        case .backgroundNoStrain:
            noStrain(&snapshot)
        case .healthOneNight, .healthAttention:
            let attention = set == .healthAttention
            let keys = ["non_rem_hr", "respiratory_rate"]
            snapshot.day.vitals.adverse = keys
            snapshot.day.vitals.outsideRange = keys
            snapshot.day.vitals.persistent = attention ? keys : []
            snapshot.day.vitals.monitorState = attention ? "attention" : "outside"
            snapshot.day.vitals.metricsWithRange = 5
            snapshot.day.vitals.metrics.respiratoryRate.value = attention ? 16.1 : 15.9
            snapshot.day.vitals.metrics.respiratoryRate.rangeLow = 14.1
            snapshot.day.vitals.metrics.respiratoryRate.rangeHigh = 15.6
            snapshot.day.vitals.metrics.respiratoryRate.position = "above"
            snapshot.day.vitals.metrics.nonRemHr.value = attention ? 60 : 59
            snapshot.day.vitals.metrics.nonRemHr.rangeLow = 51
            snapshot.day.vitals.metrics.nonRemHr.rangeHigh = 57
            snapshot.day.vitals.metrics.nonRemHr.position = "above"
            snapshot.day.vitals.metrics.hrvRmssd.value = attention ? 46 : 48
            snapshot.day.vitals.metrics.hrvRmssd.rangeLow = 41
            snapshot.day.vitals.metrics.hrvRmssd.rangeHigh = 60
            snapshot.day.vitals.metrics.spo2.value = 96
            snapshot.day.vitals.metrics.spo2.rangeLow = 95
            snapshot.day.vitals.metrics.spo2.rangeHigh = 98
            snapshot.day.vitals.metrics.skinTempDeviation.value = attention ? 0.2 : 0.1
            snapshot.day.vitals.metrics.skinTempDeviation.rangeLow = -0.3
            snapshot.day.vitals.metrics.skinTempDeviation.rangeHigh = 0.3
            snapshot.day.healthFlags = attention ? [HealthFlag(code: "vitals_outside_range", severity: "attention", message: "2 overnight vitals have been outside your usual range for 2 nights in a row, in the less favourable direction.")] : []
        case .vitalsRestingUp:
            snapshot.day.vitals.metrics.respiratoryRate.value = 14.8
            snapshot.day.vitals.metrics.respiratoryRate.position = "within"
            snapshot.day.vitals.metrics.restingHr?.value = 62
            snapshot.day.vitals.metrics.restingHr?.position = "above"
            snapshot.day.vitals.outsideRange = ["resting_hr"]
            snapshot.day.vitals.adverse = ["resting_hr"]
            snapshot.day.vitals.persistent = []
            snapshot.day.vitals.monitorState = "outside"
            // A 3.2.0 host sends the comparison constants, so one vital out reads MOSTLY IN RANGE and names it.
            snapshot.day.scoreConstants?.comparison = ComparisonConstants(steadySd: 0.5)
        case .hrvTrendBelow:
            snapshot.day.vitals.hrvTrend = HRVTrend(value: 46.1, unit: "ms", status: .available, rangeLow: 48.5,
                                                   rangeHigh: 62.7, baselineValues: 28, position: "below", nights: 6)
            snapshot.day.vitals.metrics.hrvRmssd = honestVital(snapshot.day.vitals.metrics.hrvRmssd, value: 44.1, low: 41, high: 61)
            applyHRVWeek([46.3, 45.9, nil, 49.2, 43.6, 47.8, 44.1], to: &snapshot)
        case .hrvTrendBuilding:
            snapshot.day.vitals.hrvTrend = HRVTrend(value: 54.9, unit: "ms", status: .available, rangeLow: nil,
                                                   rangeHigh: nil, baselineValues: 9, position: "no_baseline", nights: 6)
            snapshot.day.vitals.metrics.hrvRmssd.value = 55
            applyHRVWeek([54.8, 56.2, 53.6, nil, 57.9, 52.3, 55], to: &snapshot)
        case .hrvTrendFewNights:
            snapshot.day.vitals.hrvTrend = HRVTrend(value: nil, unit: "ms", status: .missing, rangeLow: 48.5,
                                                   rangeHigh: 62.7, baselineValues: 28, position: nil, nights: 3)
            applyHRVWeek([nil, nil, nil, nil, 55.6, 60.1, 56], to: &snapshot)
        case .journalFirst:
            if var journal = snapshot.journal {
                journal.startedOn = nil
                journal.entries = []
                journal.impact?.behaviours = journal.behaviours.map { JournalImpactBehaviour(key: $0.key, status: "insufficient", yesMornings: 0, noMornings: 0) }
                snapshot.journal = journal
            }
        case .journalNone:
            snapshot.journal = nil
        case .journalAll:
            if let journal = snapshot.journal { snapshot.journal = allJournalHabits(journal) }
        case .afterMidnight:
            let date = snapshot.defaultDate
            snapshot.generatedAt = ReportingZone(snapshot.timezone).withValue {
                ActivityTime.day(GoopFormat.addingDays(1, to: date)).addingTimeInterval(10 * 60)
            }
            snapshot.day.generatedAt = snapshot.generatedAt
        case .farEast:
            let zone = "Asia/Singapore"
            snapshot.day = try body("day_unstaged", Day.self)
            snapshot.sleep = try body("sleep_unstaged", Sleep.self)
            snapshot.timezone = zone
            snapshot.day.timezone = zone
            snapshot.days.timezone = zone
            snapshot.sleep.timezone = zone
            snapshot.status.timezone = zone
            snapshot.workouts.timezone = zone
            snapshot.status.providerTimezone = "Etc/UTC"
            snapshot.status.server.hostName = "Studio"
            snapshot.generatedAt = ISO8601DateFormatter().date(from: "2026-03-10T16:40:00Z")!
            snapshot.day.generatedAt = snapshot.generatedAt
        case .honestDials:
            snapshot.day.recovery.components?.optionalMissing = ["skin_temperature"]
            snapshot.day.recovery.confidence = .medium
            snapshot.day.strain.confidence = .medium
            snapshot.day.strain.hrCoverage = 0.72
        case .honest:
            applyHonestDisplay(to: &snapshot)
            applyHonestTrends(to: &snapshot)
            snapshot.day.scoreConstants?.workouts.comparisonDays = 90
            snapshot.day.scoreConstants?.workouts.comparisonMin = 3
            if let walk = snapshot.workouts.workouts.lastIndex(where: { $0.exerciseType == "WALKING" }) {
                snapshot.workouts.workouts[walk].comparison = WorkoutComparison(
                    basis: "sport", sport: "WALKING", windowDays: 90, count: 14,
                    strainMean: 3.7, strainSteady: 0.6, avgHrMean: 96, avgHrSteady: 3.2
                )
            }
        case .honestMissing:
            snapshot.sleep.need.previousCycleStrain = nil
            snapshot.sleep.need.strainExtraMinutes = 0
            snapshot.sleep.need.debtNightsUsed = 2
            snapshot.sleep.need.totalMinutes -= snapshot.day.sleep.need.strainExtraMinutes
            snapshot.sleep.sufficiency.value = 95
            snapshot.day.sleep.need = snapshot.sleep.need
            snapshot.day.sleep.sufficiency = snapshot.sleep.sufficiency
            snapshot.day.sleepPlan?.needParts.cycleStrain = nil
            snapshot.day.sleepPlan?.needParts.strainExtraMinutes = 0
            snapshot.day.sleepPlan?.needParts.debtNightsUsed = 1
            if var plan = snapshot.day.sleepPlan {
                plan.needMinutes = plan.needParts.baselineMinutes + plan.needParts.debtExtraMinutes - plan.needParts.napCreditMinutes
                plan.status = .unavailable
                plan.goals = []
                snapshot.day.sleepPlan = plan
            }
            if let index = snapshot.workouts.workouts.firstIndex(where: { $0.cycleDate == snapshot.defaultDate }) {
                snapshot.workouts.workouts[index].category = "strength"
                snapshot.workouts.workouts[index].exerciseType = "WEIGHTLIFTING"
                snapshot.workouts.workouts[index].displayName = "Weightlifting"
                snapshot.day.workouts = [snapshot.workouts.workouts[index]]
            }
            snapshot.day.vitals.metrics.skinTempDeviation.position = nil
            snapshot.freshness.deviceStale = true
            snapshot.freshness.deviceSyncSource = "scope_missing"
        case .engineOdd:
            let engine = try body("engine/odd_constants", EngineFixture.self)
            engine.apply(to: &snapshot)
        case .engineNone:
            snapshot.scoreConstants?.journal = nil
            snapshot.day.scoreConstants = nil; snapshot.sleep.scoreConstants = nil
            snapshot.day.sleep.efficiencyBand = nil; snapshot.sleep.efficiencyBand = nil
            snapshot.day.vitals.valuesNeeded = nil
            // A host before 3.2.0 sends no resting heart rate and counts five vitals.
            if snapshot.day.vitals.metrics.restingHr?.rangeLow != nil { snapshot.day.vitals.metricsWithRange -= 1 }
            snapshot.day.vitals.metrics.restingHr = nil
            snapshot.day.sleepPlan?.nightsNeeded = nil; snapshot.day.sleepPlan?.windowNights = nil
            snapshot.day.sleep.stageTypical?.nightsNeeded = nil
            snapshot.day.sleep.stageTypical?.lowPercentile = nil; snapshot.day.sleep.stageTypical?.highPercentile = nil
            snapshot.sleep.stageTypical?.nightsNeeded = nil
            snapshot.sleep.stageTypical?.lowPercentile = nil; snapshot.sleep.stageTypical?.highPercentile = nil
        case .backgroundNoHRV:
            snapshot.day.vitals.metrics.hrvRmssd.value = nil
            snapshot.day.vitals.metrics.hrvRmssd.status = .missing
            snapshot.day.vitals.metrics.hrvRmssd.position = nil
            snapshot.day.recovery.inputs.hrvRmssdMs = nil
            snapshot.sleep.hrvDetail = nil
            snapshot.sleep.overnightHrv = []
        case .backgroundChangedHRV:
            snapshot.day.vitals.metrics.hrvRmssd.value = 57
            snapshot.day.recovery.inputs.hrvRmssdMs = 57
        case .recoveryWeights: snapshot.day.recovery = try body("recovery/weights_40_30_30", Recovery.self)
        case .recoveryNoWeights: snapshot.day.recovery = try body("recovery/no_weights", Recovery.self)
        case .sleepUnstaged, .sleepEdit:
            snapshot.sleep = try body(set == .sleepEdit ? "sleep_edit/sleep_extended" : "sleep_unstaged", Sleep.self)
            snapshot.day = try body("day_unstaged", Day.self)
        case .sleepClassic:
            // Google's classic night: asleep and restless, with no light, deep or REM.
            snapshot.sleep.session?.type = "CLASSIC"
            if var hypnogram = snapshot.sleep.hypnogram {
                hypnogram.segments = hypnogram.segments.map { segment in var copy = segment; copy.stage = segment.stage == "awake" ? "restless" : "asleep"; return copy }
                snapshot.sleep.hypnogram = hypnogram
            }
            for path in [\SleepStages.light, \SleepStages.deep, \SleepStages.rem] { snapshot.sleep.stages?[keyPath: path] = SleepStage() }
        case .sleepUnknownStage:
            // A stage value the app doesn't know, inside a staged night.
            if var hypnogram = snapshot.sleep.hypnogram, let index = hypnogram.segments.firstIndex(where: { $0.stage == "rem" }) {
                hypnogram.segments[index].stage = "unknown"
                snapshot.sleep.hypnogram = hypnogram
            }
        case .noSleep:
            snapshot.day = try body("day_no_sleep", Day.self)
            snapshot.sleep = try body("sleep_no_sleep", Sleep.self)
        case .calibrating: snapshot.day = try body("day_calibrating", Day.self)
        case .strainLoad: snapshot.day = try body("day_strain_load", Day.self)
        case .strainSparse:
            snapshot.day = try body("day_strain_sparse", Day.self)
            if let index = snapshot.days.days.firstIndex(where: { $0.date == snapshot.day.date }) {
                let strain = snapshot.day.strain
                snapshot.days.days[index].cycleStatus = snapshot.day.cycle.status
                snapshot.days.days[index].strain = strain.value
                snapshot.days.days[index].strainBand = strain.band
                snapshot.days.days[index].strainStatus = strain.status
                snapshot.days.days[index].hrCoverage = strain.hrCoverage
            }
        case .newUser:
            snapshot.day = try body("day_new_user", Day.self)
            snapshot.status = try body("status_new_user", Status.self)
            snapshot.sleep.stageTypical = snapshot.day.sleep.stageTypical
        case .missingValues: blankValueBlocks(&snapshot)
        default: break
        }
        let stale = set == .stale || set == .backgroundStaleLow
        let age: TimeInterval = stale ? 6 * 3600 : set == .offline ? 2 * 86400 : 0
        let meta = SnapshotMeta(fetchedAt: snapshot.generatedAt.addingTimeInterval(-age), serverURL: "https://fixture.invalid:8787")
        return FixtureState(cached: CachedSnapshot(snapshot: snapshot, meta: meta), now: snapshot.generatedAt, offline: set == .offline)
    }

    private static func allJournalHabits(_ original: Journal) -> Journal {
        let extra: [JournalBehaviour] = [
            .init(key: "screen_in_bed", name: "Screen in bed", question: "Used a phone or screen in bed?"),
            .init(key: "stress", name: "Stress", question: "Did you feel stressed?"),
            .init(key: "sick", name: "Feeling ill", question: "Did you feel ill or run down?"),
            .init(key: "travel", name: "Travel", question: "Did you travel?"),
            .init(key: "sauna", name: "Sauna", question: "Did you use a sauna?"),
            .init(key: "cold_exposure", name: "Cold exposure", question: "An ice bath or a cold shower?"),
            .init(key: "melatonin", name: "Melatonin", question: "Did you take melatonin?")
        ]
        var journal = original
        journal.behaviours += extra
        journal.impact?.behaviours += extra.map {
            JournalImpactBehaviour(key: $0.key, status: "insufficient", yesMornings: 1, noMornings: 3)
        }
        let date = GoopFormat.addingDays(-1, to: original.defaultDate)
        return JournalPatch(date: date, answers: ["alcohol": true, "screen_in_bed": true], updatedAt: original.generatedAt).apply(to: journal)
    }

    private static func noStrain(_ snapshot: inout Snapshot) {
        snapshot.day.strain.value = nil
        snapshot.day.strain.band = nil
        snapshot.day.strain.status = .unavailable
        for index in snapshot.days.days.indices {
            snapshot.days.days[index].strain = nil
            snapshot.days.days[index].strainBand = nil
            snapshot.days.days[index].strainStatus = .unavailable
        }
    }

    private static func applyHRVWeek(_ values: [Double?], to snapshot: inout Snapshot) {
        for (index, value) in zip(snapshot.days.days.indices.suffix(values.count), values) {
            snapshot.days.days[index].hrvRmssdMs = value
        }
        snapshot.day.recovery.inputs.hrvRmssdMs = snapshot.day.vitals.metrics.hrvRmssd.value
    }

    private static func applyHonestDisplay(to snapshot: inout Snapshot) {
        let lowestBucket = snapshot.sleep.overnightHr[45].t
        snapshot.sleep.overnightHr[45].bpm = 47
        let sleepingHr = SleepingHR(status: .ok, meanBpm: 52, lowestBpm: 47, lowestAt: lowestBucket,
                                    asleepAfterLowestMinutes: 200, restingHrBpm: 56, belowRestingPct: 78,
                                    daytimeMeanBpm: 66, dropFromDaytimePct: 21, asleepCoveredMinutes: 402, daytimeCoveredMinutes: 731)
        let hrvDetail = HRVDetail(averageMs: 54, deepSleepMs: 61, entropy: 3.1)
        snapshot.sleep.sleepingHr = sleepingHr
        snapshot.sleep.hrvDetail = hrvDetail
        snapshot.day.sleep.sleepingHr = sleepingHr
        snapshot.day.sleep.hrvDetail = hrvDetail

        let values = snapshot.day.vitals.metrics
        snapshot.day.vitals.metrics = VitalMetrics(
            hrvRmssd: honestVital(values.hrvRmssd, value: 54, low: 45, high: 63),
            nonRemHr: honestVital(values.nonRemHr, value: 59, low: 52, high: 58, position: "above"),
            respiratoryRate: honestVital(values.respiratoryRate, value: 14.8, low: 14.1, high: 15.6),
            spo2: honestVital(values.spo2, value: 96.4, low: 95.8, high: 97.6),
            skinTempDeviation: honestVital(values.skinTempDeviation, value: 0.1, low: -0.2, high: 0.2)
        )
        snapshot.day.vitals.metrics.spo2.nightLow = 92.8
        snapshot.day.vitals.metrics.spo2.nightHigh = 98.6
        snapshot.day.vitals.outsideRange = ["non_rem_hr"]
        snapshot.day.vitals.adverse = ["non_rem_hr"]
    }

    private static func honestVital(_ vital: VitalMetric, value: Double, low: Double, high: Double, position: String = "within") -> VitalMetric {
        var vital = vital
        vital.value = value
        vital.rangeLow = low
        vital.rangeHigh = high
        vital.position = position
        return vital
    }

    private static func applyHonestTrends(to snapshot: inout Snapshot) {
        let bands: [(TrendMetricKey, Double, Double, String)] = [
            (.hrv, 52, 0.05, "ratio"), (.nonREMHR, 56, 1.2, "linear"), (.hours, 431, 25, "linear"),
            (.strain, 10.5, 0.5, "linear"), (.steps, 8_190, 110, "linear")
        ]
        for (metric, mean, steady, scale) in bands {
            snapshot.day.comparison?.metrics[metric.comparisonKey] = ComparisonMetric(mean: mean, steady: steady, scale: scale, availableDays: 27)
        }
        snapshot.day.scoreConstants?.comparison = ComparisonConstants(steadySd: 0.5)
        snapshot.day.recovery.inputs.hrvRmssdMs = 54
        snapshot.day.recovery.inputs.nonRemHrBpm = 59

        var rows = snapshot.days.days
        let priorMonth = rows.map { row in
            var previous = row
            previous.date = GoopFormat.addingDays(-rows.count, to: row.date)
            previous.cycleStatus = "closed"
            previous.strainStatus = .ok
            previous.strain = 9
            return previous
        }
        for index in rows.indices.dropLast(7).suffix(7) { rows[index].strain = 10.5 }
        for (index, strain) in zip(rows.indices.dropLast().suffix(6), [12.1, 9.4, 14.2, 6.8, 11.9, 13.5]) {
            rows[index].strain = strain
            rows[index].strainConfidence = strain == 6.8 ? .low : .high
        }
        rows[rows.count - 4].recoveryCalibrating = true
        rows[rows.count - 1].hrvRmssdMs = 54
        rows[rows.count - 1].nonRemHrBpm = 59
        snapshot.days.days = priorMonth + rows
        if let start = priorMonth.first?.date {
            snapshot.days.from = start
            snapshot.status.store.oldestDate = start
        }
    }

    /// Empties every value block at once: the first workout's Strain, time in bed, heart-rate coverage and the
    /// day's average heart rate, plus a detected effort with no Strain (live-polish-spec §4.1). The day is not self-consistent.
    public static func blankValueBlocks(_ snapshot: inout Snapshot) {
        let kickboxing = snapshot.day.workouts[0].id
        snapshot.day.workouts[0].strain = nil
        for index in snapshot.workouts.workouts.indices where snapshot.workouts.workouts[index].id == kickboxing { snapshot.workouts.workouts[index].strain = nil }
        snapshot.day.sleep.timeInBedMinutes = nil; snapshot.sleep.timeInBedMinutes = nil
        snapshot.day.strain.hrCoverage = nil; snapshot.day.strain.avgHrBpm = nil
        var effort = snapshot.day.workouts[0]
        effort.kind = "detected"; effort.category = "detected"; effort.id = "effort-2026-03-10T09:05:00Z"
        effort.exerciseType = nil; effort.displayName = "Detected effort"
        effort.start = ISO8601DateFormatter().date(from: "2026-03-10T09:05:00Z")!
        effort.end = ISO8601DateFormatter().date(from: "2026-03-10T09:40:00Z")!
        effort.elapsedMinutes = 35; effort.activeMinutes = nil
        effort.strain = nil; effort.trimp = nil; effort.hrCoverage = nil; effort.confidence = nil
        effort.avgHrBpm = nil; effort.peakHrBpm = nil; effort.zonesMinutes = nil
        effort.provider = nil; effort.source = nil; effort.original = nil; effort.edit = nil; effort.edited = nil
        effort.suggested = nil; effort.notes = nil; effort.rpe = nil; effort.origin = nil; effort.pausedMinutes = nil
        effort.merged = []; effort.pauses = []; effort.hrSeries = []
        snapshot.day.workouts.append(effort)
    }
}
struct EngineFixture: Decodable {
    var scoreConstants: ScoreConstants
    var calibration: Counts
    var vitalsValuesNeeded: Int
    var sleepPlan: Plan
    var stageTypical: Typical
    var comparisonWindowDays: Int
    var collectorIntervalMinutes: Int
    struct Counts: Decodable { var valuesNeeded: Int; var valuesForFullConfidence: Int }
    struct Plan: Decodable { var nightsNeeded: Int; var windowNights: Int }
    struct Typical: Decodable { var windowNights: Int; var nightsNeeded: Int; var lowPercentile: Int; var highPercentile: Int }

    func apply(to snapshot: inout Snapshot) {
        snapshot.day.scoreConstants = scoreConstants; snapshot.sleep.scoreConstants = scoreConstants
        snapshot.day.recovery.calibration.valuesNeeded = calibration.valuesNeeded
        snapshot.day.recovery.calibration.valuesForFullConfidence = calibration.valuesForFullConfidence
        snapshot.day.vitals.valuesNeeded = vitalsValuesNeeded
        snapshot.day.sleepPlan?.nightsNeeded = sleepPlan.nightsNeeded; snapshot.day.sleepPlan?.windowNights = sleepPlan.windowNights
        snapshot.day.sleep.stageTypical?.windowNights = stageTypical.windowNights
        snapshot.day.sleep.stageTypical?.nightsNeeded = stageTypical.nightsNeeded
        snapshot.day.sleep.stageTypical?.lowPercentile = stageTypical.lowPercentile
        snapshot.day.sleep.stageTypical?.highPercentile = stageTypical.highPercentile
        snapshot.sleep.stageTypical?.windowNights = stageTypical.windowNights
        snapshot.sleep.stageTypical?.nightsNeeded = stageTypical.nightsNeeded
        snapshot.sleep.stageTypical?.lowPercentile = stageTypical.lowPercentile
        snapshot.sleep.stageTypical?.highPercentile = stageTypical.highPercentile
        snapshot.day.comparison?.windowDays = comparisonWindowDays
        snapshot.status.collector.intervalMinutes = collectorIntervalMinutes
    }
}
#endif
