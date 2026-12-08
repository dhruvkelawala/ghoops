package v2report_test

import (
	"encoding/json"
	"os"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func profileFixtureState(t *testing.T) store2.State2 {
	t.Helper()
	var state store2.State2
	raw, err := os.ReadFile("../../fixtures/v2/inputs/store_full.json")
	if err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(raw, &state); err != nil {
		t.Fatal(err)
	}
	return state
}

func TestDayUsesTRIMPForSexAndReportsItsCoefficients(t *testing.T) {
	state := profileFixtureState(t)
	now := time.Date(2026, time.March, 10, 14, 30, 0, 0, time.UTC)
	for _, tc := range []struct {
		sex, fallback, model string
		a, b                 float64
	}{
		{"", "banister_b192", "banister_b192", 0.64, 1.92},
		{"female", "banister_b192", "banister_b167", 0.86, 1.67},
		{"male", "banister_b167", "banister_b192", 0.64, 1.92},
		{"not_stated", "banister_b167", "banister_b167", 0.86, 1.67},
	} {
		t.Run(tc.sex+"/"+tc.fallback, func(t *testing.T) {
			cfg := config.Defaults()
			if tc.sex != "" {
				cfg.Sex = &tc.sex
			}
			cfg.TrimpProfile = tc.fallback
			builder, err := v2report.New(state, now, cfg, v2report.Options{})
			if err != nil {
				t.Fatal(err)
			}
			day := builder.Day("2026-03-10")
			coefficients := day.Constants.Strain.Trimp
			if day.Config.TrimpProfile != tc.fallback || coefficients.A != tc.a || coefficients.B != tc.b {
				t.Errorf("fallback or coefficients differ: %s, %+v", day.Config.TrimpProfile, coefficients)
			}
			strain := day.Strain
			if strain.Rest == nil || strain.Max == nil || strain.Expected == nil || strain.Until == nil || strain.Trimp == nil || strain.Value == nil {
				t.Fatal("fixture day has no Strain")
			}
			input := score.MinuteInput{Rest: *strain.Rest, Max: *strain.Max, Expected: *strain.Expected}
			for _, hr := range state.HRMinutes {
				for _, minute := range hr.Windows {
					if minute.Start >= day.Cycle.Start.Unix() && minute.Start < strain.Until.Unix() {
						input.Averages = append(input.Averages, minute.Avg)
					}
				}
			}
			want := score.ComputeMinutes(input, tc.model)
			if want.Strain == nil || *strain.Value != *want.Strain || *strain.Trimp != want.Trimp {
				t.Errorf("day did not use %s", tc.model)
			}
		})
	}
}

func TestStatusProfileShowsEffectiveValuesAndFallbacks(t *testing.T) {
	now := time.Date(2026, time.March, 10, 14, 30, 0, 0, time.UTC)
	state := profileFixtureState(t)
	status := func(state store2.State2, cfg config.Values) *v2report.Profile {
		t.Helper()
		b, err := v2report.New(state, now, cfg, v2report.Options{})
		if err != nil {
			t.Fatal(err)
		}
		p := b.Status().Profile
		if p == nil {
			t.Fatal("status omitted profile")
		}
		return p
	}
	cfg := config.Defaults()
	p := status(state, cfg)
	if p.TrimpProfile.From != "default" || p.FitbitAge == nil || *p.FitbitAge != 30 || p.ConfirmedAt != nil ||
		p.Age.Source == nil || *p.Age.Source != "fitbit_profile" || p.Age.Value == nil || *p.Age.Value != 30 {
		t.Fatal("missing default profile or Fitbit age")
	}
	cfg.TrimpProfile = "banister_b167"
	if p = status(state, cfg); p.TrimpProfile.From != "config" || p.TrimpProfile.Value != "banister_b167" {
		t.Fatal("status did not identify the configured model")
	}
	cfg.Sex, cfg.BirthYear, cfg.MaxHR = fixturePointer("male"), fixturePointer(1991), fixturePointer(200)
	p = status(state, cfg)
	if p.TrimpProfile.From != "sex" || p.TrimpProfile.Value != "banister_b192" || p.TrimpProfile.Fallback != "banister_b167" {
		t.Fatal("status lost the sex selection or its configured fallback")
	}
	if p.Age.Value == nil || *p.Age.Value != 35 || p.Age.Source == nil || *p.Age.Source != "birth_year" ||
		p.MaxHR.Value == nil || *p.MaxHR.Value != 200 || p.MaxHR.Source == nil || *p.MaxHR.Source != "override" ||
		p.MaxHREstimate.Value == nil || *p.MaxHREstimate.Value != 184 || p.MaxHREstimate.Source == nil || *p.MaxHREstimate.Source != "age_predicted_birth_year" {
		t.Fatal("status lost the override or the estimate behind it")
	}
	p = status(store2.Empty(), config.Defaults())
	if p.FitbitAge != nil || p.Age.Value != nil || p.Age.Source != nil || p.MaxHR.Value != nil || p.MaxHR.Source != nil ||
		p.MaxHREstimate.Value != nil || p.MaxHREstimate.Source != nil {
		t.Fatal("status supplied an age or maximum without a source")
	}
}
