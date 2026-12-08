package score

import (
	"math"
	"time"
)

// VO2 uses the maximum heart rate from Strain for the same date.
func (e *Engine) VO2(date string, strain Strain) VO2Max {
	out := e.fitbitVO2(date)
	var values [VO2RestingDays]float64
	resting := values[:0]
	day := e.Date(date)
	for offset := 0; offset < VO2RestingDays; offset++ {
		if value := e.RestingHR(day.AddDate(0, 0, -offset).Format(time.DateOnly)); value != nil && *value > 0 {
			resting = append(resting, *value)
		}
	}
	out.RestingDays = len(resting)
	estimate, reason := estimateVO2(resting, strain.Max, strain.MaxSource, vo2Factor(e.Config.Sex))
	out.Estimate = estimate
	if out.Value == nil {
		if estimate == nil {
			out.Reason = &reason
			return out
		}
		out.Value, out.Date = &estimate.Value, &date
		out.Source, out.Estimated, out.Status = ptr("ghoops_estimate"), ptr(true), "available"
	}
	if _, edges, why := e.vo2Norm(date); edges != nil {
		level, gap := edges.classify(*out.Value)
		out.Level, out.ToNextLevel = &level, gap
	} else {
		out.LevelReason = &why
	}
	return out
}

func (e *Engine) fitbitVO2(date string) VO2Max {
	out := VO2Max{Unit: "ml_per_kg_min", Status: "missing"}
	if len(e.points["daily-vo2-max"]) == 0 {
		return out
	}
	day := e.Date(date)
	for offset := 0; offset <= 30; offset++ {
		label := day.AddDate(0, 0, -offset).Format(time.DateOnly)
		for _, point := range e.points["daily-vo2-max"][label] {
			if v := point.point.VO2; v != nil && v.VO2 != nil {
				out.Value, out.Date = rounded(number(v.VO2), 1), &label
				out.CardioFitnessLevel, out.Estimated = text(v.Level), v.Estimated
				out.Source, out.Status = ptr("google_health"), "available"
				return out
			}
		}
	}
	return out
}

func estimateVO2(resting []float64, maximum *float64, source *string, factor float64) (*VO2Estimate, string) {
	if len(resting) < VO2RestingMinDays {
		return nil, "insufficient_resting_hr"
	}
	rest := median(resting)
	if maximum == nil || source == nil || *maximum <= rest {
		return nil, "max_hr_unknown"
	}
	return &VO2Estimate{
		Value:       round(factor*(*maximum)/rest, 1),
		RestingHR:   round(rest, 1),
		MaxHR:       int(math.Round(*maximum)),
		MaxHRSource: *source,
	}, ""
}

func vo2Factor(sex *string) float64 {
	if sex != nil && *sex == "female" {
		return VO2FactorFemale
	}
	return VO2Factor
}

func (e *Engine) vo2Norm(date string) (*VO2Group, *VO2LevelEdges, string) {
	if e.Config.Sex == nil {
		return nil, nil, "sex_unset"
	}
	sex := *e.Config.Sex
	if sex == "not_stated" {
		return nil, nil, "sex_not_stated"
	}
	age, _ := e.age(date)
	if age == nil {
		return nil, nil, "age_unknown"
	}
	decade := *age / 10 * 10
	edges, ok := VO2Norms[sex][decade]
	if !ok {
		return nil, nil, "age_out_of_range"
	}
	return &VO2Group{Sex: sex, AgeFrom: decade, AgeTo: decade + 9}, &edges, ""
}

func (edges VO2LevelEdges) classify(value float64) (string, *float64) {
	switch {
	case value < edges.P20:
		return "low", ptr(round(edges.P20-value, 1))
	case value < edges.P50:
		return "below_average", ptr(round(edges.P50-value, 1))
	case value < edges.P80:
		return "above_average", ptr(round(edges.P80-value, 1))
	default:
		return "high", nil
	}
}
