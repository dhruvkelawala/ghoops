package config_test

import (
	"encoding/json"
	"errors"
	"os"
	"path/filepath"
	"testing"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func TestProfileFileValidation(t *testing.T) {
	f := config.File{Path: filepath.Join(testutil.Dir(t), "config.json")}
	for _, tc := range []struct {
		body  string
		valid bool
	}{
		{`{"sex":"female","birth_year":1900}`, true},
		{`{"sex":"male","birth_year":2100}`, true},
		{`{"sex":"not_stated","birth_year":null}`, true},
		{`{"sex":null,"profile_sources":{},"profile_confirmed_at":"2026-03-10T14:30:00Z"}`, true},
		{`{"sex":"other"}`, false},
		{`{"birth_year":1899}`, false},
		{`{"birth_year":2101}`, false},
		{`{"birth_year":1991.5}`, false},
		{`{"profile_sources":{"trimp_profile":"config"}}`, false},
		{`{"profile_sources":{"sex":"mac"}}`, false},
		{`{"profile_sources":null}`, false},
		{`{"profile_confirmed_at":"2026-03-10"}`, false},
	} {
		if err := os.WriteFile(f.Path, []byte(tc.body), 0600); err != nil {
			t.Fatal(err)
		}
		if _, err := f.Load(); (err == nil) != tc.valid {
			t.Errorf("load %s: %v", tc.body, err)
		}
	}
}

func TestProfileSourcesSurviveSetAndClearOnUnset(t *testing.T) {
	f := config.File{Path: filepath.Join(testutil.Dir(t), "config.json")}
	writeFixture := func(body string) {
		t.Helper()
		if err := os.WriteFile(f.Path, []byte(body), 0600); err != nil {
			t.Fatal(err)
		}
	}
	checkOmitted := func(keys ...string) {
		t.Helper()
		raw, err := os.ReadFile(f.Path)
		if err != nil {
			t.Fatal(err)
		}
		var stored map[string]json.RawMessage
		if err := json.Unmarshal(raw, &stored); err != nil {
			t.Fatal(err)
		}
		for _, key := range keys {
			if _, present := stored[key]; present {
				t.Errorf("config file still has %s", key)
			}
		}
	}
	writeFixture(`{"max_hr_override_bpm":190,"sleep_base_need_minutes":480}`)
	values, err := f.Load()
	if err != nil || values.ProfileSource("sex") != "default" || values.ProfileSource("birth_year") != "default" ||
		values.ProfileSource("max_hr_override_bpm") != "config" || values.ProfileSource("sleep_base_need_minutes") != "config" {
		t.Fatal("source inference for old config", err)
	}
	if _, err := f.Set(t.Context(), "strain_intent", "restore", 2026); err != nil {
		t.Fatal(err)
	}
	checkOmitted("sex", "birth_year", "profile_sources", "profile_confirmed_at")

	for _, tc := range []struct{ key, value string }{
		{"sex", "female"}, {"birth_year", "1991"}, {"max_hr_override_bpm", "190"}, {"sleep_base_need_minutes", "450"},
	} {
		if _, err := f.Set(t.Context(), tc.key, tc.value, 2026); err != nil {
			t.Fatal(err)
		}
		if values, err := f.Load(); err != nil || values.ProfileSources[tc.key] != "config" || values.ProfileSource(tc.key) != "config" {
			t.Fatalf("set %s did not persist an explicit source: %v", tc.key, err)
		}
		if tc.key == "sleep_base_need_minutes" {
			values, err = f.Unset(t.Context(), tc.key)
		} else {
			values, err = f.Set(t.Context(), tc.key, "null", 2026)
		}
		if err != nil || values.ProfileSources[tc.key] != "" || values.ProfileSource(tc.key) != "default" {
			t.Fatalf("clearing %s did not remove its source: %v", tc.key, err)
		}
	}
	if _, err := f.Set(t.Context(), "sex", "other", 2026); !errors.Is(err, config.ErrInvalid) {
		t.Fatal("invalid sex accepted", err)
	}

	writeFixture(`{"sex":"female","profile_sources":{"sex":"iphone"},"profile_confirmed_at":"2026-03-10T14:30:00Z"}`)
	values, err = f.Unset(t.Context(), "profile")
	if err != nil || values.Sex == nil || *values.Sex != "female" || values.ProfileSource("sex") != "config" {
		t.Fatal("unsetting profile changed a value", err)
	}
	checkOmitted("profile_sources", "profile_confirmed_at")
}
