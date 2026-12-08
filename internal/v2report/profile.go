package v2report

import (
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/score"
)

type Profile struct {
	ConfirmedAt   *time.Time                    `json:"confirmed_at"`
	Sex           ProfileSex                    `json:"sex"`
	TrimpProfile  ProfileTrimp                  `json:"trimp_profile"`
	BirthYear     ProfileRange[*int]            `json:"birth_year"`
	FitbitAge     *int                          `json:"fitbit_age"`
	Age           score.ProfileReading[int]     `json:"age"`
	MaxHROverride ProfileRange[*int]            `json:"max_hr_override_bpm"`
	MaxHR         score.ProfileReading[float64] `json:"max_hr"`
	MaxHREstimate score.ProfileReading[float64] `json:"max_hr_estimate"`
	SleepBaseNeed ProfileSleepNeed              `json:"sleep_base_need_minutes"`
}

type ProfileSex struct {
	Value   *string  `json:"value"`
	Source  string   `json:"source"`
	Options []string `json:"options"`
}

type ProfileTrimp struct {
	Value    string              `json:"value"`
	From     string              `json:"from"`
	Fallback string              `json:"fallback"`
	Default  string              `json:"default"`
	Options  []score.TrimpOption `json:"options"`
}

type ProfileRange[T int | *int] struct {
	Value  T      `json:"value"`
	Source string `json:"source"`
	Min    int    `json:"min"`
	Max    int    `json:"max"`
}

type ProfileSleepNeed struct {
	ProfileRange[int]
	Default int `json:"default"`
}

type ProfileResponse struct {
	Envelope
	Profile Profile `json:"profile"`
}

func (b *Builder) SavedProfile() ProfileResponse {
	date := b.engine.DefaultDate()
	return ProfileResponse{Envelope: b.envelope("profile", date), Profile: b.profile(date)}
}

func (b *Builder) profile(date string) Profile {
	e := b.engine
	cfg := e.Config
	metrics := e.ProfileMetrics(date)
	minYear, maxYear := config.BirthYearRange(e.Date(e.Today()).Year())
	trimp, from := e.TrimpProfile()
	return Profile{
		ConfirmedAt: cfg.ProfileConfirmedAt,
		Sex:         ProfileSex{Value: cfg.Sex, Source: cfg.ProfileSource("sex"), Options: config.SexOptions()},
		TrimpProfile: ProfileTrimp{
			Value: trimp, From: from, Fallback: cfg.TrimpProfile,
			Default: config.DefaultTrimpProfile, Options: score.TrimpOptions(),
		},
		BirthYear:     ProfileRange[*int]{Value: cfg.BirthYear, Source: cfg.ProfileSource("birth_year"), Min: minYear, Max: maxYear},
		FitbitAge:     metrics.FitbitAge,
		Age:           metrics.Age,
		MaxHROverride: ProfileRange[*int]{Value: cfg.MaxHR, Source: cfg.ProfileSource("max_hr_override_bpm"), Min: config.MinMaxHR, Max: config.MaxMaxHR},
		MaxHR:         metrics.MaxHR,
		MaxHREstimate: metrics.MaxHREstimate,
		SleepBaseNeed: ProfileSleepNeed{
			ProfileRange: ProfileRange[int]{Value: cfg.SleepBaseNeed, Source: cfg.ProfileSource("sleep_base_need_minutes"), Min: config.MinSleepBaseNeed, Max: config.MaxSleepBaseNeed},
			Default:      config.DefaultSleepBaseNeed,
		},
	}
}
