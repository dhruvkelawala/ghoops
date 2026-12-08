package v2report

import (
	"math"

	"github.com/dhruvkelawala/ghoops/internal/score"
)

const (
	linearScale = "linear"
	ratioScale  = "ratio"
)

type ComparisonValue struct {
	Mean   *float64 `json:"mean"`
	Days   int      `json:"available_days"`
	Steady *float64 `json:"steady"`
	Scale  string   `json:"scale"`
}
type Comparison struct {
	Window  int               `json:"window_days"`
	From    string            `json:"from"`
	To      string            `json:"to"`
	Min     int               `json:"min_days"`
	Metrics ComparisonMetrics `json:"metrics"`
}
type ComparisonMetrics struct {
	Recovery    ComparisonValue `json:"recovery"`
	Strain      ComparisonValue `json:"strain"`
	Performance ComparisonValue `json:"sleep_performance"`
	Asleep      ComparisonValue `json:"asleep_minutes"`
	Efficiency  ComparisonValue `json:"efficiency_pct"`
	Restorative ComparisonValue `json:"restorative_minutes"`
	HRV         ComparisonValue `json:"hrv_rmssd_ms"`
	NonREMHR    ComparisonValue `json:"non_rem_hr_bpm"`
	RHR         ComparisonValue `json:"resting_hr_bpm"`
	RR          ComparisonValue `json:"respiratory_rate_bpm"`
	SpO2        ComparisonValue `json:"spo2_pct"`
	Temperature ComparisonValue `json:"skin_temp_deviation_c"`
	Steps       ComparisonValue `json:"steps"`
	Zones13     ComparisonValue `json:"zones_1_3_minutes"`
	Zones45     ComparisonValue `json:"zones_4_5_minutes"`
	Strength    ComparisonValue `json:"strength_minutes"`
	Sufficiency ComparisonValue `json:"sleep_sufficiency"`
}

func (b *Builder) comparison(date string) Comparison {
	end := b.engine.Date(date)
	out := Comparison{Window: score.ComparisonDays, From: end.AddDate(0, 0, -score.ComparisonDays).Format("2006-01-02"), To: end.AddDate(0, 0, -1).Format("2006-01-02"), Min: score.ComparisonMinDays}
	rows := make([]DayRow, 0, score.ComparisonDays)
	for k := score.ComparisonDays; k >= 1; k-- {
		rows = append(rows, b.row(end.AddDate(0, 0, -k).Format("2006-01-02")))
	}
	metrics := &out.Metrics
	for _, metric := range []struct {
		result *ComparisonValue
		value  func(DayRow) *float64
		places int
		floor  float64
		scale  string
	}{
		{&metrics.Recovery, func(r DayRow) *float64 { return r.Recovery }, 1, 0, linearScale},
		{&metrics.Strain, func(r DayRow) *float64 { return r.Strain }, 1, 0, linearScale},
		{&metrics.Performance, func(r DayRow) *float64 { return r.Performance }, 1, 0, linearScale},
		{&metrics.Sufficiency, func(r DayRow) *float64 { return r.Sufficiency }, 1, 0, linearScale},
		{&metrics.Asleep, func(r DayRow) *float64 { return floatValue(r.Asleep) }, 1, 0, linearScale},
		{&metrics.Efficiency, func(r DayRow) *float64 { return floatValue(r.Efficiency) }, 1, 0, linearScale},
		{&metrics.Restorative, func(r DayRow) *float64 { return floatValue(r.Restorative) }, 1, 0, linearScale},
		{&metrics.HRV, func(r DayRow) *float64 { return r.HRV }, 1, score.SDFloorLnRMSSD, ratioScale},
		{&metrics.NonREMHR, func(r DayRow) *float64 { return floatValue(r.NonREMHR) }, 1, score.SDFloorNonREMHR, linearScale},
		{&metrics.RHR, func(r DayRow) *float64 { return r.RHR }, 1, score.SDFloorRestingHR, linearScale},
		{&metrics.RR, func(r DayRow) *float64 { return r.RR }, 1, score.SDFloorRespRate, linearScale},
		{&metrics.SpO2, func(r DayRow) *float64 { return r.SpO2 }, 1, score.SDFloorSpO2, linearScale},
		{&metrics.Temperature, func(r DayRow) *float64 { return r.Temperature }, 2, score.SDFloorSkinTemp, linearScale},
		{&metrics.Steps, func(r DayRow) *float64 { return r.Steps }, 0, 0, linearScale},
		{&metrics.Zones13, func(r DayRow) *float64 { return floatValue(r.Zones13) }, 1, 0, linearScale},
		{&metrics.Zones45, func(r DayRow) *float64 { return floatValue(r.Zones45) }, 1, 0, linearScale},
		{&metrics.Strength, func(r DayRow) *float64 { return floatValue(r.Strength) }, 1, 0, linearScale},
	} {
		values := make([]float64, 0, len(rows))
		for _, row := range rows {
			if value := metric.value(row); hasScaleValue(value, metric.scale) {
				values = append(values, scaleValue(*value, metric.scale))
			}
		}
		*metric.result = comparisonValue(values, metric.places, metric.floor, metric.scale)
	}
	return out
}

func comparisonValue(values []float64, places int, floor float64, scale string) ComparisonValue {
	out := ComparisonValue{Days: len(values), Scale: scale}
	if out.Days < score.ComparisonMinDays {
		return out
	}
	mean, sd := meanSD(values)
	out.Mean = ptr(roundPlaces(unscaleValue(mean, scale), places))
	out.Steady = ptr(roundPlaces(score.ComparisonSteadySD*math.Max(sd, floor), places+1))
	return out
}

func meanSD(values []float64) (mean, sd float64) {
	for _, value := range values {
		mean += value
	}
	mean /= float64(len(values))
	for _, value := range values {
		difference := value - mean
		sd += difference * difference
	}
	return mean, math.Sqrt(sd / float64(len(values)-1))
}

func hasScaleValue(value *float64, scale string) bool {
	return value != nil && (scale != ratioScale || *value > 0)
}

func scaleValue(value float64, scale string) float64 {
	if scale == ratioScale {
		return math.Log(value)
	}
	return value
}

func unscaleValue(value float64, scale string) float64 {
	if scale == ratioScale {
		return math.Exp(value)
	}
	return value
}

func roundPlaces(value float64, places int) float64 {
	factor := math.Pow10(places)
	return math.Round(value*factor) / factor
}
func floatValue(value *int) *float64 {
	if value == nil {
		return nil
	}
	return ptr(float64(*value))
}
func intValue(value *float64) *int {
	if value == nil {
		return nil
	}
	return ptr(int(math.Round(*value)))
}
func (b *Builder) strength(date string, workouts []score.Workout) *int {
	sum, count := 0.0, 0
	for _, workout := range workouts {
		if (workout.Kind == "recorded" || workout.Kind == "goop") && workout.Category == "strength" {
			sum += workout.Elapsed
			count++
		}
	}
	if count == 0 && b.engine.MissingStatus(date, "exercise", "list") != "missing" {
		return nil
	}
	return ptr(int(math.Round(sum)))
}
