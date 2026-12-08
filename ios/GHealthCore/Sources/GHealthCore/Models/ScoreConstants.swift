/// The engine's numbers (contract §5.1.1). Nil when the Mac predates them; never substitute values.
public struct ScoreConstants: Codable, Sendable, Equatable {
    public var recovery: RecoveryConstants
    public var baseline: BaselineConstants?
    public var strain: StrainModel
    public var strainTarget: StrainTargetConstants?
    public var sleep: SleepConstants
    public var workouts: WorkoutOverlap
    public var vitals: VitalConstants?
    public var hrvTrend: HRVTrendConstants?
    public var comparison: ComparisonConstants?
    public var journal: JournalConstants?
    public var vo2Max: VO2Constants?
}

public struct VO2Constants: Codable, Sendable, Equatable {
    public var factor: Double
    public var restingDays: Int
    public var restingMinDays: Int
    public var typicalError: Double
    public var norm: String
    public var group: VO2Group?
    public var levels: VO2LevelEdges?
}

public struct VO2Group: Codable, Sendable, Equatable {
    public var sex: String
    public var ageFrom: Int
    public var ageTo: Int
}

public struct VO2LevelEdges: Codable, Sendable, Equatable {
    public var belowAverage: Double
    public var aboveAverage: Double
    public var high: Double
}

public struct Band3Edges: Codable, Sendable, Equatable {
    public var medium: Int
    public var high: Int
}

public struct RecoveryConstants: Codable, Sendable, Equatable {
    public var bands: Band3Edges
    public var penaltyMax: Double
    public var penaltyOnsetSd: Double?
}

public struct BaselineConstants: Codable, Sendable, Equatable {
    public var winsorK: Double
    public var madNormalScale: Double
    public var winsorMinValues: Int
    public var nonRemHrSdFloor: Double?
    public var nonRemHrMinBpm: Int?
    public var nonRemHrMaxBpm: Int?
}

public struct StrainModel: Codable, Sendable, Equatable {
    public var bands: StrainBandEdges
    public var zonesHrr: ZoneFloors
    public var trimp: TrimpCoefficients
    public var scale: StrainScale
    public var coverage: CoverageCuts
    public var peakMinuteRank: Int?
    public var belowFloorFactor: Double?
}

public struct StrainBandEdges: Codable, Sendable, Equatable {
    public var moderate: Double
    public var strenuous: Double
    public var allOut: Double
}

public struct StrainTargetConstants: Codable, Sendable, Equatable {
    public var load: StrainLoadConstants
}

public struct StrainLoadConstants: Codable, Sendable, Equatable {
    public var chronicDays: Int
    public var acuteDays: Int
    public var minLoads: Int
    public var recoveryGain: Double
    public var fatigueGain: Double
}

public struct ZoneFloors: Codable, Sendable, Equatable {
    public var z1: Double
    public var z2: Double
    public var z3: Double
    public var z4: Double
    public var z5: Double
    public var all: [Double] { [z1, z2, z3, z4, z5] }
}

public struct TrimpCoefficients: Codable, Sendable, Equatable {
    public var a: Double
    public var b: Double
}

public struct StrainScale: Codable, Sendable, Equatable {
    public var k: Double
    public var trimpCap: Double
}

public struct CoverageCuts: Codable, Sendable, Equatable {
    public var medium: Double
    public var high: Double
}

public struct SleepConstants: Codable, Sendable, Equatable {
    public var unstagedCountsAs: String?
    public var performanceBands: Band3Edges
    public var consistencyBands: Band3Edges
    public var efficiencyBands: Band3Edges
    public var composite: SleepCompositeConstants?
    public var debt: SleepDebtConstants?
    public var consistency: SleepConsistencyConstants?
    public var sleepingHr: SleepingHRConstants?
}

public struct SleepConsistencyConstants: Codable, Sendable, Equatable {
    public var days: Int
    public var minPairs: Int
}

public struct SleepDebtConstants: Codable, Sendable, Equatable {
    public var nights: Int
    public var factor: Double
    public var repayFactor: Double
    public var maxMinutes: Int
}

public struct SleepCompositeConstants: Codable, Sendable, Equatable {
    public var weights: SleepCompositeWeights
    public var efficiencyZeroPct: Int
    public var efficiencyFullPct: Int
}

public struct WorkoutOverlap: Codable, Sendable, Equatable {
    public var recordedHiddenOverlap: Double
    public var effortHiddenOverlap: Double
    public var comparisonDays: Int?
    public var comparisonMin: Int?
}


public struct HRVTrendConstants: Codable, Sendable, Equatable {
    public var days: Int
    public var minNights: Int
    public var bandSd: Double
    public var minBaseline: Int
}

public struct VitalConstants: Codable, Sendable, Equatable {
    public var rangeSd: Double
    public var attentionNights: Int
    public var attentionMinVitals: Int
}

public struct ComparisonConstants: Codable, Sendable, Equatable {
    public var steadySd: Double?
}

public struct SleepingHRConstants: Codable, Sendable, Equatable {
    public var minAsleepMinutes: Int
    public var minDaytimeMinutes: Int
}

public struct JournalConstants: Codable, Sendable, Equatable {
    public var windowDays: Int?
    public var minAnswers: Int?
    public var seFactor: Double?
}
