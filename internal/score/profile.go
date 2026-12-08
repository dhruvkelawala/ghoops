package score

import (
	"encoding/json"

	"github.com/dhruvkelawala/ghoops/internal/config"
)

type TrimpOption struct {
	ID         string `json:"id"`
	Population string `json:"population"`
}

type ProfileReading[T int | float64] struct {
	Value  *T      `json:"value"`
	Source *string `json:"source"`
}

type ProfileMetrics struct {
	FitbitAge     *int
	Age           ProfileReading[int]
	MaxHR         ProfileReading[float64]
	MaxHREstimate ProfileReading[float64]
}

func (e *Engine) ProfileMetrics(date string) ProfileMetrics {
	age, source := e.age(date)
	_, _, maxHR, maxSource := e.rates(date)
	estimate, estimateSource := maxHR, maxSource
	if e.Config.MaxHR != nil {
		withoutOverride := *e
		withoutOverride.Config.MaxHR = nil
		_, _, estimate, estimateSource = withoutOverride.rates(date)
	}
	out := ProfileMetrics{
		FitbitAge:     e.fitbitAge(),
		MaxHR:         ProfileReading[float64]{maxHR, maxSource},
		MaxHREstimate: ProfileReading[float64]{estimate, estimateSource},
	}
	if age != nil {
		out.Age = ProfileReading[int]{age, &source}
	}
	return out
}

func TrimpOptions() []TrimpOption {
	return []TrimpOption{{ID: config.TrimpB192, Population: "male"}, {ID: config.TrimpB167, Population: "female"}}
}

func (e *Engine) TrimpProfile() (id, from string) {
	if e.Config.Sex != nil {
		for _, option := range TrimpOptions() {
			if *e.Config.Sex == option.Population {
				return option.ID, "sex"
			}
		}
	}
	if e.Config.TrimpProfile == config.DefaultTrimpProfile {
		return e.Config.TrimpProfile, config.SourceDefault
	}
	return e.Config.TrimpProfile, config.SourceConfig
}

func trimpCoefficients(profile string) (a, b float64) {
	if profile == config.TrimpB167 {
		return TrimpA167, TrimpB167
	}
	return TrimpA, TrimpB
}

func (e *Engine) age(date string) (*int, string) {
	if year := e.Config.BirthYear; year != nil {
		if age := e.Date(date).Year() - *year; age >= 1 {
			return &age, "birth_year"
		}
	}
	if age := e.fitbitAge(); age != nil {
		return age, "fitbit_profile"
	}
	return nil, ""
}

func (e *Engine) fitbitAge() *int {
	resource := e.State.User["profile"]
	var profile struct {
		Age *int `json:"age"`
	}
	if resource.Status != "ok" || json.Unmarshal(resource.Body, &profile) != nil {
		return nil
	}
	return profile.Age
}
