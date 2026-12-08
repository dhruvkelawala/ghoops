package score

// Constants is contract §5.1.1 `score_constants`: the engine numbers the app shows or computes with.
type Constants struct {
	Recovery     RecoveryConstants     `json:"recovery"`
	Baseline     BaselineConstants     `json:"baseline"`
	Strain       StrainModel           `json:"strain"`
	StrainTarget StrainTargetConstants `json:"strain_target"`
	Sleep        SleepConstants        `json:"sleep"`
	Workouts     WorkoutConstants      `json:"workouts"`
	Vitals       VitalConstants        `json:"vitals"`
	HRVTrend     HRVTrendConstants     `json:"hrv_trend"`
	Journal      JournalConstants      `json:"journal"`
	Comparison   ComparisonConstants   `json:"comparison"`
	VO2Max       VO2Constants          `json:"vo2_max"`
}
type ComparisonConstants struct {
	SteadySD float64 `json:"steady_sd"`
}
type StrainTargetConstants struct {
	Load StrainLoadConstants `json:"load"`
}
type StrainLoadConstants struct {
	ChronicDays  int     `json:"chronic_days"`
	AcuteDays    int     `json:"acute_days"`
	MinLoads     int     `json:"min_loads"`
	RecoveryGain float64 `json:"recovery_gain"`
	FatigueGain  float64 `json:"fatigue_gain"`
}
type Band3Edges struct {
	Medium int `json:"medium"`
	High   int `json:"high"`
}
type RecoveryConstants struct {
	Bands          Band3Edges `json:"bands"`
	PenaltyMax     float64    `json:"penalty_max"`
	PenaltyOnsetSD float64    `json:"penalty_onset_sd"`
}
type BaselineConstants struct {
	WinsorK         float64 `json:"winsor_k"`
	MADNormalScale  float64 `json:"mad_normal_scale"`
	WinsorMinValues int     `json:"winsor_min_values"`
	NonREMHRFloor   float64 `json:"non_rem_hr_sd_floor"`
	NonREMHRMin     int     `json:"non_rem_hr_min_bpm"`
	NonREMHRMax     int     `json:"non_rem_hr_max_bpm"`
}
type StrainModel struct {
	Bands            StrainBandEdges   `json:"bands"`
	Zones            ZoneFloors        `json:"zones_hrr"`
	Trimp            TrimpCoefficients `json:"trimp"`
	Scale            StrainScale       `json:"scale"`
	Coverage         CoverageCuts      `json:"coverage"`
	PeakMinuteRank   int               `json:"peak_minute_rank"`
	BelowFloorFactor float64           `json:"below_floor_factor"`
}
type StrainBandEdges struct {
	Moderate  float64 `json:"moderate"`
	Strenuous float64 `json:"strenuous"`
	AllOut    float64 `json:"all_out"`
}
type ZoneFloors struct {
	Z1 float64 `json:"z1"`
	Z2 float64 `json:"z2"`
	Z3 float64 `json:"z3"`
	Z4 float64 `json:"z4"`
	Z5 float64 `json:"z5"`
}
type TrimpCoefficients struct {
	A float64 `json:"a"`
	B float64 `json:"b"`
}
type StrainScale struct {
	K        float64 `json:"k"`
	TrimpCap float64 `json:"trimp_cap"`
}
type CoverageCuts struct {
	Medium float64 `json:"medium"`
	High   float64 `json:"high"`
}
type SleepConstants struct {
	UnstagedCountsAs string              `json:"unstaged_counts_as"`
	Performance      Band3Edges          `json:"performance_bands"`
	Consistency      Band3Edges          `json:"consistency_bands"`
	Efficiency       Band3Edges          `json:"efficiency_bands"`
	Composite        CompositeConstants  `json:"composite"`
	Debt             SleepDebtConstants  `json:"debt"`
	Regularity       RegularityConstants `json:"consistency"`
	SleepingHR       SleepingHRConstants `json:"sleeping_hr"`
}
type SleepingHRConstants struct {
	MinAsleepMinutes  int `json:"min_asleep_minutes"`
	MinDaytimeMinutes int `json:"min_daytime_minutes"`
}
type RegularityConstants struct {
	Days     int `json:"days"`
	MinPairs int `json:"min_pairs"`
}
type SleepDebtConstants struct {
	Nights      int     `json:"nights"`
	Factor      float64 `json:"factor"`
	RepayFactor float64 `json:"repay_factor"`
	MaxMinutes  int     `json:"max_minutes"`
}
type CompositeConstants struct {
	Weights        CompositeWeights `json:"weights"`
	EfficiencyZero int              `json:"efficiency_zero_pct"`
	EfficiencyFull int              `json:"efficiency_full_pct"`
}
type WorkoutConstants struct {
	Recorded       float64 `json:"recorded_hidden_overlap"`
	Effort         float64 `json:"effort_hidden_overlap"`
	ComparisonDays int     `json:"comparison_days"`
	ComparisonMin  int     `json:"comparison_min"`
}

type VitalConstants struct {
	RangeSD            float64 `json:"range_sd"`
	AttentionNights    int     `json:"attention_nights"`
	AttentionMinVitals int     `json:"attention_min_vitals"`
}

type HRVTrendConstants struct {
	Days        int     `json:"days"`
	MinNights   int     `json:"min_nights"`
	BandSD      float64 `json:"band_sd"`
	MinBaseline int     `json:"min_baseline"`
}

type VO2Constants struct {
	Factor         float64        `json:"factor"`
	RestingDays    int            `json:"resting_days"`
	RestingMinDays int            `json:"resting_min_days"`
	TypicalError   float64        `json:"typical_error"`
	Norm           string         `json:"norm"`
	Group          *VO2Group      `json:"group"`
	Levels         *VO2LevelEdges `json:"levels"`
}

type VO2Group struct {
	Sex     string `json:"sex"`
	AgeFrom int    `json:"age_from"`
	AgeTo   int    `json:"age_to"`
}

type VO2LevelEdges struct {
	P20 float64 `json:"below_average"`
	P50 float64 `json:"above_average"`
	P80 float64 `json:"high"`
}

func (e *Engine) Constants(date string) Constants {
	profile, _ := e.TrimpProfile()
	a, b := trimpCoefficients(profile)
	group, levels, _ := e.vo2Norm(date)
	return Constants{
		Recovery: RecoveryConstants{
			Bands:          Band3Edges{Medium: RecoveryMediumMin, High: RecoveryHighMin},
			PenaltyMax:     PenaltyMax,
			PenaltyOnsetSD: PenaltyOnsetSD,
		},
		Baseline: BaselineConstants{
			WinsorK:         BaselineWinsorK,
			MADNormalScale:  MADNormalScale,
			WinsorMinValues: BaselineWinsorMinValues,
			NonREMHRFloor:   SDFloorNonREMHR,
			NonREMHRMin:     NonREMHRMin,
			NonREMHRMax:     NonREMHRMax,
		},
		Strain: StrainModel{
			Bands: StrainBandEdges{Moderate: StrainModerateMin, Strenuous: StrainStrenuousMin, AllOut: StrainAllOutMin},
			Zones: ZoneFloors{Z1: HRRFloor, Z2: Zone2HRR, Z3: Zone3HRR, Z4: Zone4HRR, Z5: Zone5HRR},
			Trimp: TrimpCoefficients{A: a, B: b}, Scale: StrainScale{K: StrainK, TrimpCap: StrainTrimpCap},
			Coverage:         CoverageCuts{Medium: CoverageMedium, High: CoverageHigh},
			PeakMinuteRank:   PeakMinuteRank,
			BelowFloorFactor: HRRBelowFactor,
		},
		StrainTarget: StrainTargetConstants{Load: StrainLoadConstants{
			ChronicDays:  StrainLoadChronicDays,
			AcuteDays:    StrainLoadAcuteDays,
			MinLoads:     StrainLoadMinLoads,
			RecoveryGain: StrainLoadRecoveryGain,
			FatigueGain:  StrainLoadFatigueGain,
		}},
		Sleep: SleepConstants{
			UnstagedCountsAs: "asleep",
			Performance:      Band3Edges{Medium: SleepPerformanceMediumMin, High: SleepPerformanceHighMin},
			Consistency:      Band3Edges{Medium: ConsistencyMediumMin, High: ConsistencyHighMin},
			Efficiency:       Band3Edges{Medium: EfficiencyMediumMin, High: EfficiencyHighMin},
			Composite: CompositeConstants{
				Weights:        CompositeWeights{Sufficiency: CompositeWeightSufficiency, Consistency: CompositeWeightConsistency, Efficiency: CompositeWeightEfficiency},
				EfficiencyZero: CompositeEfficiencyZero,
				EfficiencyFull: CompositeEfficiencyFull,
			},
			Debt:       SleepDebtConstants{Nights: DebtNights, Factor: DebtFactor, RepayFactor: DebtRepayFactor, MaxMinutes: DebtMax},
			Regularity: RegularityConstants{Days: ConsistencyDays, MinPairs: ConsistencyMinPairs},
			SleepingHR: SleepingHRConstants{MinAsleepMinutes: SleepingHRMinMinutes, MinDaytimeMinutes: SleepingHRDaytimeMinMinutes},
		},
		Workouts:   WorkoutConstants{Recorded: RecordedHiddenOverlap, Effort: EffortOverlap, ComparisonDays: WorkoutComparisonDays, ComparisonMin: WorkoutComparisonMin},
		Vitals:     VitalConstants{RangeSD: VitalRangeSD, AttentionNights: VitalAttentionNights, AttentionMinVitals: VitalAttentionMinVitals},
		HRVTrend:   HRVTrendConstants{Days: HRVTrendDays, MinNights: HRVTrendMinNights, BandSD: HRVTrendBandSD, MinBaseline: HRVTrendMinBaseline},
		Journal:    JournalConstants{WindowDays: JournalWindowDays, MinAnswers: JournalMinAnswers, SEFactor: JournalSEFactor},
		Comparison: ComparisonConstants{SteadySD: ComparisonSteadySD},
		VO2Max: VO2Constants{
			Factor: vo2Factor(e.Config.Sex), RestingDays: VO2RestingDays, RestingMinDays: VO2RestingMinDays,
			TypicalError: VO2TypicalError, Norm: "friend_2022_treadmill", Group: group, Levels: levels,
		},
	}
}
