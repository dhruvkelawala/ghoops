package config

import "slices"

const (
	SourceDefault       = "default"
	SourceConfig        = "config"
	SourceIPhone        = "iphone"
	SourceAppleHealth   = "apple_health"
	TrimpB192           = "banister_b192"
	TrimpB167           = "banister_b167"
	DefaultTrimpProfile = TrimpB192

	MinMaxHR             = 120
	MaxMaxHR             = 230
	MinSleepBaseNeed     = 360
	MaxSleepBaseNeed     = 600
	DefaultSleepBaseNeed = 450
)

func SexOptions() []string { return []string{"female", "male", "not_stated"} }

func BirthYearRange(year int) (min, max int) { return year - 100, year - 13 }

func (v Values) ProfileSource(key string) string {
	if source, ok := v.ProfileSources[key]; ok {
		return source
	}
	var isDefault bool
	switch key {
	case "sex":
		isDefault = v.Sex == nil
	case "birth_year":
		isDefault = v.BirthYear == nil
	case "max_hr_override_bpm":
		isDefault = v.MaxHR == nil
	case "sleep_base_need_minutes":
		isDefault = v.SleepBaseNeed == DefaultSleepBaseNeed
	default:
		return ""
	}
	if isDefault {
		return SourceDefault
	}
	return SourceConfig
}

func isProfileKey(key string) bool {
	switch key {
	case "sex", "birth_year", "max_hr_override_bpm", "sleep_base_need_minutes":
		return true
	}
	return false
}

func (v Values) validateProfile() error {
	if v.Sex != nil && !slices.Contains(SexOptions(), *v.Sex) {
		return ErrInvalid
	}
	if v.BirthYear != nil && (*v.BirthYear < 1900 || *v.BirthYear > 2100) {
		return ErrInvalid
	}
	for key, source := range v.ProfileSources {
		if !isProfileKey(key) {
			return ErrInvalid
		}
		switch source {
		case SourceDefault, SourceConfig, SourceIPhone, SourceAppleHealth:
		default:
			return ErrInvalid
		}
	}
	return nil
}
