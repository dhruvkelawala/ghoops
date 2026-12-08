package score

const (
	VitalRangeSD              = 1.25
	VitalAttentionNights      = 2
	VitalAttentionMinVitals   = 2
	SpO2FlagSD                = 2.0
	HRVTrendDays              = 7
	HRVTrendMinNights         = 4
	HRVTrendBandSD            = 1.0
	HRVTrendMinBaseline       = 14
	VO2Factor                 = 15.3
	VO2FactorFemale           = 14.5
	VO2RestingDays            = 14
	VO2RestingMinDays         = 7
	VO2TypicalError           = 6.7
	StageTypicalNights        = 30
	StageTypicalMinNights     = 7
	StageTypicalLowQuantile   = 0.25
	StageTypicalHighQuantile  = 0.75
	ComparisonDays            = 30
	ComparisonMinDays         = 7
	ComparisonSteadySD        = 0.5
	WorkoutComparisonDays     = 90
	WorkoutComparisonMin      = 3
	Version                   = "3.4.0"
	BaselineWindowDays        = 42
	BaselineMaxValues         = 28
	BaselineMinValues         = 7
	BaselineWinsorMinValues   = 3
	BaselineWinsorK           = 2.5
	MADNormalScale            = 1.4826
	CalibratedValues          = 14
	SDFloorLnRMSSD            = 0.10
	SDFloorRestingHR          = 2.0
	SDFloorNonREMHR           = 2.0
	NonREMHRMin               = 25
	NonREMHRMax               = 200
	SDFloorRespRate           = 0.4
	SDFloorSpO2               = 0.5
	SDFloorSkinTemp           = 0.10
	ZClamp                    = 3.0
	WeightHRV                 = 0.55
	WeightNonREMHR            = 0.20
	WeightSleep               = 0.25
	PenaltyOnsetSD            = 1.5
	PenaltyMax                = 10.0
	RecoveryHighMin           = 67
	RecoveryMediumMin         = 34
	TrimpA                    = 0.64
	TrimpB                    = 1.92
	TrimpA167                 = 0.86
	TrimpB167                 = 1.67
	Zone2HRR                  = 0.50
	Zone3HRR                  = 0.60
	Zone4HRR                  = 0.70
	Zone5HRR                  = 0.85
	StrainModerateMin         = 10.0
	StrainStrenuousMin        = 14.0
	StrainAllOutMin           = 18.0
	SleepPerformanceHighMin   = 85
	SleepPerformanceMediumMin = 70
	ConsistencyHighMin        = 80
	ConsistencyMediumMin      = 60
	EfficiencyHighMin         = 90
	EfficiencyMediumMin       = 85
	RecordedHiddenOverlap     = 0.5
	PeakMinuteRank            = 2
	HRRFloor                  = 0.30
	HRRBelowFactor            = 0.15
	StrainK                   = 10.0
	StrainTrimpCap            = 700.0
	CoverageHigh              = 0.80
	CoverageMedium            = 0.50
	TypicalWakeDays           = 14
	TypicalWakeMinNights      = 3
	TypicalWakeDefaultMinutes = 420
	EffortHRR                 = 0.50
	EffortMinMinutes          = 10
	EffortMaxGap              = 2
	EffortOverlap             = 0.5
	SleepBaseNeedMinutes      = 450
	StrainExtraPerPoint       = 4.0
	StrainExtraFrom           = 10.0
	StrainExtraMax            = 45
	DebtFactor                = 0.25
	DebtRepayFactor           = 0.5
	DebtNights                = 3
	DebtMax                   = 60
	NapCreditMax              = 120
	NeedMin                   = 300
	NeedMax                   = 720
	ConsistencyDays           = 4
	ConsistencyMinPairs       = 2
	CollectorStaleMinutes     = 90
	DeviceStaleMinutes        = 360
)

// VO2Norms holds the FRIEND 2022 treadmill percentiles by sex and age decade.
var VO2Norms = map[string]map[int]VO2LevelEdges{
	"male": {
		20: {35.2, 46.5, 54.5},
		30: {29.8, 39.7, 50.0},
		40: {26.7, 35.3, 45.2},
		50: {22.2, 29.2, 38.3},
		60: {18.5, 24.6, 32.0},
		70: {15.9, 20.6, 25.9},
		80: {14.8, 17.6, 21.4},
	},
	"female": {
		20: {27.2, 36.6, 44.8},
		30: {21.9, 28.3, 37.0},
		40: {19.7, 25.7, 33.0},
		50: {18.5, 22.9, 28.4},
		60: {15.4, 19.6, 24.3},
		70: {14.0, 17.2, 20.8},
		80: {12.6, 15.4, 18.4},
	},
}

const (
	StrainTargetBase            = 6.0
	StrainTargetPerRecovery     = 0.12
	StrainTargetHalfWidth       = 1.5
	StrainTargetRestoreOffset   = -3.0
	StrainTargetOverreachOffset = 2.0
	StrainLoadChronicDays       = 42
	StrainLoadAcuteDays         = 7
	StrainLoadMinLoads          = 28
	StrainLoadRecoveryGain      = 0.5
	StrainLoadFatigueGain       = 0.5
)

const (
	CompositeWeightSufficiency = 0.70
	CompositeWeightConsistency = 0.15
	CompositeWeightEfficiency  = 0.15
	CompositeEfficiencyZero    = 70
	CompositeEfficiencyFull    = 90
)
