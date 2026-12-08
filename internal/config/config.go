package config

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"io"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/hostname"
	"github.com/dhruvkelawala/ghoops/internal/secure"
)

var ErrInvalid = errors.New("invalid configuration")
var errUnchanged = errors.New("configuration unchanged")

type Values struct {
	Score
	Week               WeekTargets       `json:"week_targets"`
	HostName           *string           `json:"host_name"`
	ProfileSources     map[string]string `json:"profile_sources"`
	ProfileConfirmedAt *time.Time        `json:"profile_confirmed_at"`
}

// Score holds the settings that change scores; read bodies echo it as score_config.
type Score struct {
	MaxHR         *int              `json:"max_hr_override_bpm"`
	SleepBaseNeed int               `json:"sleep_base_need_minutes"`
	TrimpProfile  string            `json:"trimp_profile"`
	SportAliases  map[string]string `json:"sport_aliases"`
	StrainIntent  string            `json:"strain_intent"`
	WakeTarget    *string           `json:"wake_target"`
	Sex           *string           `json:"sex"`
	BirthYear     *int              `json:"birth_year"`
}

type WeekTargets struct {
	SleepMinutes    int `json:"sleep_minutes"`
	SleepNights     int `json:"sleep_nights"`
	ActivityMinutes int `json:"activity_minutes"`
	StrengthDays    int `json:"strength_days"`
}

var weekKeys = map[string]struct {
	min, max, fallback int
	field              func(*WeekTargets) *int
}{
	"week_sleep_minutes":    {240, 720, 420, func(w *WeekTargets) *int { return &w.SleepMinutes }},
	"week_sleep_nights":     {1, 7, 5, func(w *WeekTargets) *int { return &w.SleepNights }},
	"week_activity_minutes": {1, 1000, 150, func(w *WeekTargets) *int { return &w.ActivityMinutes }},
	"week_strength_days":    {1, 7, 2, func(w *WeekTargets) *int { return &w.StrengthDays }},
}

func Defaults() Values {
	values := Values{
		Score:          Score{SleepBaseNeed: DefaultSleepBaseNeed, TrimpProfile: DefaultTrimpProfile, SportAliases: map[string]string{}, StrainIntent: "maintain"},
		ProfileSources: map[string]string{},
	}
	for _, key := range weekKeys {
		*key.field(&values.Week) = key.fallback
	}
	return values
}

type File struct{ Path string }

func (f File) Load() (Values, error) {
	values := Defaults()
	file, err := secure.OpenPrivate(f.Path, os.O_RDONLY)
	if errors.Is(err, os.ErrNotExist) {
		return values, nil
	}
	if err != nil {
		return values, errors.New("cannot open configuration")
	}
	defer file.Close()
	b, err := io.ReadAll(io.LimitReader(file, 65537))
	if err != nil || len(b) > 65536 {
		return values, errors.New("cannot read configuration")
	}
	decoder := json.NewDecoder(bytes.NewReader(b))
	decoder.DisallowUnknownFields()
	fileValues := struct {
		*Values
		RetiredSleepMode json.RawMessage `json:"sleep_score_mode"`
	}{Values: &values}
	if decoder.Decode(&fileValues) != nil || decoder.Decode(new(any)) != io.EOF {
		return values, ErrInvalid
	}
	if bytes.Equal(bytes.TrimSpace(b), []byte("null")) {
		return values, ErrInvalid
	}
	var fields map[string]json.RawMessage
	if json.Unmarshal(b, &fields) != nil {
		return values, ErrInvalid
	}
	// The decoder replaces invalid UTF-8 before Validate sees the string.
	if !utf8.Valid(fields["host_name"]) {
		return values, ErrInvalid
	}
	for _, key := range []string{"sleep_base_need_minutes", "trimp_profile", "sport_aliases", "strain_intent", "week_targets", "profile_sources"} {
		if bytes.Equal(bytes.TrimSpace(fields[key]), []byte("null")) {
			return values, ErrInvalid
		}
	}
	return values, values.Validate()
}

var aliasSource = regexp.MustCompile(`^[A-Z][A-Z0-9_]{0,39}$`)
var wakeTime = regexp.MustCompile(`^([01][0-9]|2[0-3]):[0-5][0-9]$`)

func (v Values) Validate() error {
	if v.StrainIntent != "restore" && v.StrainIntent != "maintain" && v.StrainIntent != "overreach" {
		return ErrInvalid
	}
	if v.WakeTarget != nil && !wakeTime.MatchString(*v.WakeTarget) {
		return ErrInvalid
	}
	if v.HostName != nil {
		name, ok := hostname.Clean(*v.HostName)
		if !ok || name != *v.HostName {
			return ErrInvalid
		}
	}
	if len(v.SportAliases) > 20 {
		return ErrInvalid
	}
	for source, target := range v.SportAliases {
		if !aliasSource.MatchString(source) || activities.Sports[target] == "" || source == target {
			return ErrInvalid
		}
	}
	if v.MaxHR != nil && (*v.MaxHR < MinMaxHR || *v.MaxHR > MaxMaxHR) || v.SleepBaseNeed < MinSleepBaseNeed || v.SleepBaseNeed > MaxSleepBaseNeed || v.TrimpProfile != TrimpB192 && v.TrimpProfile != TrimpB167 {
		return ErrInvalid
	}
	for _, key := range weekKeys {
		if n := *key.field(&v.Week); n < key.min || n > key.max {
			return ErrInvalid
		}
	}
	return v.validateProfile()
}

// Update reads and saves the latest config under the same lock used by all writers.
func (f File) Update(ctx context.Context, change func(*Values) error) (Values, error) {
	unlock, err := secure.Lock(ctx, filepath.Dir(f.Path), "config.lock")
	if err != nil {
		return Defaults(), err
	}
	defer unlock()
	values, err := f.Load()
	if err != nil {
		return values, err
	}
	if err := change(&values); err != nil {
		if errors.Is(err, errUnchanged) {
			return values, nil
		}
		return values, err
	}
	if err := values.Validate(); err != nil {
		return values, err
	}
	return values, f.save(values)
}

func (f File) Set(ctx context.Context, key, value string, year int) (Values, error) {
	if value == "null" && (key == "sex" || key == "birth_year" || key == "max_hr_override_bpm") {
		return f.Unset(ctx, key)
	}
	return f.Update(ctx, func(values *Values) error {
		if err := values.set(key, value, year); err != nil {
			return err
		}
		if isProfileKey(key) {
			values.ProfileSources[key] = SourceConfig
		}
		return nil
	})
}

func (values *Values) set(key, value string, year int) error {
	switch key {
	case "sex":
		values.Sex = &value
	case "birth_year":
		n, err := strconv.Atoi(value)
		min, max := BirthYearRange(year)
		if err != nil || n < min || n > max {
			return ErrInvalid
		}
		values.BirthYear = &n
	case "max_hr_override_bpm":
		n, err := strconv.Atoi(value)
		if err != nil {
			return ErrInvalid
		}
		values.MaxHR = &n
	case "sleep_base_need_minutes":
		n, err := strconv.Atoi(value)
		if err != nil {
			return ErrInvalid
		}
		values.SleepBaseNeed = n
	case "trimp_profile":
		values.TrimpProfile = value
	case "strain_intent":
		values.StrainIntent = value
	case "wake_target":
		values.WakeTarget = nil
		if value != "null" {
			values.WakeTarget = &value
		}
	case "host_name":
		if value == "null" {
			values.HostName = nil
			break
		}
		name, ok := hostname.Clean(value)
		if !ok {
			return ErrInvalid
		}
		values.HostName = &name
	case "week_sleep_minutes", "week_sleep_nights", "week_activity_minutes", "week_strength_days":
		n, err := strconv.Atoi(value)
		if err != nil {
			return ErrInvalid
		}
		*weekKeys[key].field(&values.Week) = n
	default:
		source, ok := strings.CutPrefix(key, "sport_alias.")
		if !ok {
			return ErrInvalid
		}
		values.SportAliases[source] = value
	}
	return nil
}

func (f File) Unset(ctx context.Context, key string) (Values, error) {
	return f.Update(ctx, func(values *Values) error { return values.unset(key) })
}

func (values *Values) unset(key string) error {
	if source, ok := strings.CutPrefix(key, "sport_alias."); ok {
		if !aliasSource.MatchString(source) {
			return ErrInvalid
		}
		if _, exists := values.SportAliases[source]; !exists {
			return errUnchanged
		}
		delete(values.SportAliases, source)
		return nil
	}
	defaults := Defaults()
	switch key {
	case "profile":
		clear(values.ProfileSources)
		values.ProfileConfirmedAt = nil
	case "sex":
		values.Sex = nil
	case "birth_year":
		values.BirthYear = nil
	case "max_hr_override_bpm":
		values.MaxHR = nil
	case "sleep_base_need_minutes":
		values.SleepBaseNeed = defaults.SleepBaseNeed
	case "trimp_profile":
		values.TrimpProfile = defaults.TrimpProfile
	case "strain_intent":
		values.StrainIntent = defaults.StrainIntent
	case "wake_target":
		values.WakeTarget = nil
	case "host_name":
		values.HostName = nil
	default:
		week, ok := weekKeys[key]
		if !ok {
			return ErrInvalid
		}
		*week.field(&values.Week) = week.fallback
	}
	delete(values.ProfileSources, key)
	return nil
}

func (f File) save(values Values) error {
	dir := filepath.Dir(f.Path)
	if err := secure.PrivateDir(dir); err != nil {
		return err
	}
	if file, err := secure.OpenPrivate(f.Path, os.O_RDONLY); err == nil {
		file.Close()
	} else if !errors.Is(err, os.ErrNotExist) {
		return errors.New("cannot replace configuration")
	}
	b, err := json.Marshal(struct {
		Values
		Sex                *string           `json:"sex,omitempty"`
		BirthYear          *int              `json:"birth_year,omitempty"`
		ProfileSources     map[string]string `json:"profile_sources,omitempty"`
		ProfileConfirmedAt *time.Time        `json:"profile_confirmed_at,omitempty"`
	}{values, values.Sex, values.BirthYear, values.ProfileSources, values.ProfileConfirmedAt})
	if err != nil {
		return err
	}
	file, err := os.CreateTemp(dir, ".config-*")
	if err != nil {
		return errors.New("cannot write configuration")
	}
	defer os.Remove(file.Name())
	if _, err = file.Write(append(b, '\n')); err == nil {
		err = file.Sync()
	}
	closeErr := file.Close()
	if err == nil {
		err = closeErr
	}
	if err != nil {
		return errors.New("cannot write configuration")
	}
	if err = os.Rename(file.Name(), f.Path); err != nil {
		return errors.New("cannot replace configuration")
	}
	return nil
}
