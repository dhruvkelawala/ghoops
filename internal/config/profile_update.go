package config

import (
	"encoding/json"
	"slices"
	"time"
)

type ProfileFieldError string

func (field ProfileFieldError) Error() string {
	return "Invalid profile field: " + string(field) + "."
}

type ProfileUpdate struct {
	sex       *string
	birthYear *int
	maxHR     *int
	sleepNeed int
	sources   map[string]string
}

func DecodeProfileUpdate(raw []byte) (ProfileUpdate, error) {
	var update ProfileUpdate
	var fields map[string]json.RawMessage
	if json.Unmarshal(raw, &fields) != nil || fields == nil {
		return update, ProfileFieldError("body")
	}
	var sleepNeed *int
	var sources map[string]json.RawMessage
	for _, field := range []struct {
		name   string
		target any
	}{
		{"sex", &update.sex}, {"birth_year", &update.birthYear}, {"max_hr_override_bpm", &update.maxHR},
		{"sleep_base_need_minutes", &sleepNeed}, {"sources", &sources},
	} {
		if json.Unmarshal(fields[field.name], field.target) != nil {
			return update, ProfileFieldError(field.name)
		}
	}
	if sleepNeed == nil {
		return update, ProfileFieldError("sleep_base_need_minutes")
	}
	update.sleepNeed = *sleepNeed
	update.sources = make(map[string]string, 4)
	for _, key := range []string{"sex", "birth_year", "max_hr_override_bpm", "sleep_base_need_minutes"} {
		var source string
		if json.Unmarshal(sources[key], &source) != nil || source == "" {
			return update, ProfileFieldError("sources")
		}
		update.sources[key] = source
	}
	return update, nil
}

func (u ProfileUpdate) Apply(values *Values, now time.Time) error {
	if u.sex != nil && !slices.Contains(SexOptions(), *u.sex) {
		return ProfileFieldError("sex")
	}
	sameYear := sameValue(u.birthYear, values.BirthYear)
	minYear, maxYear := BirthYearRange(now.Year())
	if u.birthYear != nil && (*u.birthYear < minYear || *u.birthYear > maxYear) &&
		!(sameYear && u.sources["birth_year"] == values.ProfileSource("birth_year")) {
		return ProfileFieldError("birth_year")
	}
	if u.maxHR != nil && (*u.maxHR < MinMaxHR || *u.maxHR > MaxMaxHR) {
		return ProfileFieldError("max_hr_override_bpm")
	}
	if u.sleepNeed < MinSleepBaseNeed || u.sleepNeed > MaxSleepBaseNeed {
		return ProfileFieldError("sleep_base_need_minutes")
	}
	for _, field := range []struct {
		key                             string
		set, isDefault, same, healthKit bool
	}{
		{"sex", u.sex != nil, u.sex == nil, sameValue(u.sex, values.Sex), u.sex != nil && (*u.sex == "female" || *u.sex == "male")},
		{"birth_year", u.birthYear != nil, u.birthYear == nil, sameYear, u.birthYear != nil},
		{"max_hr_override_bpm", u.maxHR != nil, u.maxHR == nil, sameValue(u.maxHR, values.MaxHR), false},
		{"sleep_base_need_minutes", true, u.sleepNeed == DefaultSleepBaseNeed, u.sleepNeed == values.SleepBaseNeed, false},
	} {
		var valid bool
		switch u.sources[field.key] {
		case SourceDefault:
			valid = field.isDefault
		case SourceConfig:
			valid = field.same && values.ProfileSource(field.key) == SourceConfig
		case SourceIPhone:
			valid = field.set
		case SourceAppleHealth:
			valid = field.healthKit
		}
		if !valid {
			return ProfileFieldError("sources")
		}
	}
	values.Sex = u.sex
	values.BirthYear = u.birthYear
	values.MaxHR = u.maxHR
	values.SleepBaseNeed = u.sleepNeed
	values.ProfileSources = u.sources
	confirmed := now.UTC()
	values.ProfileConfirmedAt = &confirmed
	return nil
}

func sameValue[T comparable](left, right *T) bool {
	if left == nil || right == nil {
		return left == right
	}
	return *left == *right
}
