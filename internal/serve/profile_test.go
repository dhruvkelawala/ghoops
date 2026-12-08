package serve_test

import (
	"encoding/json"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/cli"
	"github.com/dhruvkelawala/ghoops/internal/secure"
	"github.com/dhruvkelawala/ghoops/internal/serve"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

const profilePath = "/v2/profile"
const profileMedia = "application/json"

func newProfileServer(t *testing.T) *editServer {
	t.Helper()
	return newFixtureServer(t, "full", time.Date(2026, 3, 10, 14, 30, 0, 0, time.UTC))
}

func profileFixture(t *testing.T, name string) []byte {
	t.Helper()
	body, err := os.ReadFile("../../fixtures/v2/profile/" + name + ".json")
	if err != nil {
		t.Fatal(err)
	}
	return body
}

func profileBody(t *testing.T, change func(map[string]any, map[string]any)) string {
	t.Helper()
	var body map[string]any
	if err := json.Unmarshal(profileFixture(t, "put_valid"), &body); err != nil {
		t.Fatal(err)
	}
	change(body, body["sources"].(map[string]any))
	raw, err := json.Marshal(body)
	if err != nil {
		t.Fatal(err)
	}
	return string(raw)
}

func readProfile(t *testing.T, s *editServer) *v2report.Profile {
	t.Helper()
	w := s.request(http.MethodGet, "/v2/status", "", "", true)
	var status v2report.Status
	if w.Code != 200 || json.Unmarshal(w.Body.Bytes(), &status) != nil || status.Profile == nil {
		t.Fatalf("status profile missing, HTTP %d", w.Code)
	}
	return status.Profile
}

func TestPutProfileSavesAndRebuildsTheProfile(t *testing.T) {
	s := newProfileServer(t)
	for key, value := range map[string]string{
		"trimp_profile": "banister_b167", "sport_alias.KICKBOXING": "BOXING", "strain_intent": "restore", "wake_target": "06:45", "week_sleep_nights": "4", "host_name": "Studio",
	} {
		if _, err := s.config.Set(t.Context(), key, value, 2026); err != nil {
			t.Fatal(err)
		}
	}
	before, err := s.config.Load()
	if err != nil {
		t.Fatal(err)
	}
	raw := string(profileFixture(t, "put_valid"))
	put := func(body string) v2report.ProfileResponse {
		t.Helper()
		w := s.request(http.MethodPut, profilePath, body, profileMedia, true)
		var result v2report.ProfileResponse
		if w.Code != 200 || json.Unmarshal(w.Body.Bytes(), &result) != nil || result.Kind != "profile" || result.Profile.ConfirmedAt == nil {
			t.Fatalf("PUT profile failed: HTTP %d, %s", w.Code, w.Body.String())
		}
		return result
	}
	first := put(raw)
	testutil.CompareJSON(t, first, profileFixture(t, "response"), false)
	if got := readProfile(t, s); !reflect.DeepEqual(*got, first.Profile) {
		t.Fatal("status differs from the successful PUT")
	}
	if !strings.Contains(s.logs.String(), `"path":"/v2/profile"`) || strings.Contains(s.logs.String(), `"female"`) || strings.Contains(s.logs.String(), `"birth_year"`) {
		t.Fatal("logs must identify the route without the request body")
	}
	s.now = s.now.Add(time.Second)
	second := put(raw)
	if !second.Profile.ConfirmedAt.After(*first.Profile.ConfirmedAt) {
		t.Fatal("the second PUT did not advance confirmation time")
	}
	first.Profile.ConfirmedAt = second.Profile.ConfirmedAt
	if !reflect.DeepEqual(first.Profile, second.Profile) {
		t.Fatal("repeating a PUT changed more than confirmation time")
	}
	s.handler, err = serve.New(s.settings)
	if err != nil {
		t.Fatal(err)
	}
	if got := readProfile(t, s); !reflect.DeepEqual(*got, second.Profile) {
		t.Fatal("a restarted handler did not reopen the saved profile")
	}
	_ = put(profileBody(t, func(body, sources map[string]any) {
		body["trimp_profile"] = "banister_b192"
		body["future_field"] = []bool{true}
		sources["future_field"] = []bool{true}
	}))
	after, err := s.config.Load()
	if err != nil {
		t.Fatal(err)
	}
	before.Sex, before.BirthYear, before.MaxHR, before.SleepBaseNeed = after.Sex, after.BirthYear, after.MaxHR, after.SleepBaseNeed
	before.ProfileSources, before.ProfileConfirmedAt = after.ProfileSources, after.ProfileConfirmedAt
	if !reflect.DeepEqual(before, after) {
		t.Fatal("PUT changed unrelated config keys")
	}
}

func TestPutProfileValidation(t *testing.T) {
	s := newProfileServer(t)
	invalid := func(raw, field string) {
		t.Helper()
		w := s.request(http.MethodPut, profilePath, raw, profileMedia, true)
		var body v2report.ErrorBody
		if w.Code != 400 || json.Unmarshal(w.Body.Bytes(), &body) != nil || body.Error == nil || body.Error.Code != "invalid_request" || body.Error.Message != "Invalid profile field: "+field+"." {
			t.Fatalf("want 400 for %s, got %d %s", field, w.Code, w.Body.String())
		}
	}
	for _, field := range []string{"body", "sex", "birth_year", "max_hr_override_bpm", "sleep_base_need_minutes", "sources"} {
		invalid(string(profileFixture(t, "put_invalid_"+field)), field)
		if field != "body" {
			invalid(profileBody(t, func(body, _ map[string]any) { delete(body, field) }), field)
		}
	}
	for _, change := range []func(body, sources map[string]any){
		func(_, sources map[string]any) { sources["sex"] = "unknown" },
		func(_, sources map[string]any) { sources["sex"] = "default" },
		func(body, _ map[string]any) { body["sex"] = "not_stated" },
		func(body, _ map[string]any) { body["birth_year"] = nil },
		func(body, sources map[string]any) {
			body["max_hr_override_bpm"], sources["max_hr_override_bpm"] = 190, "apple_health"
		},
		func(_, sources map[string]any) { sources["max_hr_override_bpm"] = "iphone" },
		func(_, sources map[string]any) { sources["birth_year"] = "config" },
	} {
		invalid(profileBody(t, change), "sources")
	}
	for field, value := range map[string]any{"sex": false, "birth_year": 1991.5, "max_hr_override_bpm": "190", "sleep_base_need_minutes": nil} {
		invalid(profileBody(t, func(body, _ map[string]any) { body[field] = value }), field)
	}
	for _, tc := range []struct {
		method, path, media, raw string
		auth                     bool
		status                   int
	}{
		{"PUT", profilePath, profileMedia, "{}", false, 401},
		{"GET", profilePath, "", "", true, 405},
		{"PUT", profilePath + "/", profileMedia, "{}", true, 404},
		{"PUT", profilePath + "?future=1", profileMedia, "{}", true, 400},
		{"PUT", profilePath + "?", profileMedia, "{}", true, 400},
		{"PUT", profilePath, "text/plain", "{}", true, 400},
		{"PUT", profilePath, profileMedia, strings.Repeat(" ", (64<<10)+1), true, 413},
	} {
		w := s.request(tc.method, tc.path, tc.raw, tc.media, tc.auth)
		if w.Code != tc.status || tc.status == 405 && w.Header().Get("Allow") != "PUT" {
			t.Errorf("%s %s: got %d %s, want %d", tc.method, tc.path, w.Code, w.Header().Get("Allow"), tc.status)
		}
	}
	if _, err := os.Stat(s.config.Path); !os.IsNotExist(err) {
		t.Fatal("invalid profile PUT created a config file")
	}
}

func TestPutProfileKeepsAnUnchangedYearThatAgedOut(t *testing.T) {
	s := newProfileServer(t)
	if _, err := s.config.Set(t.Context(), "birth_year", "1926", 2026); err != nil {
		t.Fatal(err)
	}
	s.now = s.now.AddDate(1, 0, 0)
	for _, tc := range []struct {
		year, status int
		source       string
	}{
		{1925, 400, "config"}, {1926, 400, "iphone"}, {1926, 200, "config"}, {1930, 400, "config"},
	} {
		raw := profileBody(t, func(body, sources map[string]any) {
			body["birth_year"], sources["birth_year"] = tc.year, tc.source
		})
		if w := s.request(http.MethodPut, profilePath, raw, profileMedia, true); w.Code != tc.status {
			t.Fatalf("year %d with source %s: HTTP %d, want %d", tc.year, tc.source, w.Code, tc.status)
		}
	}
	p := readProfile(t, s)
	if p.BirthYear.Value == nil || *p.BirthYear.Value != 1926 || p.BirthYear.Min != 1927 || p.BirthYear.Source != "config" || p.ConfirmedAt == nil {
		t.Fatal("profile did not keep its stored year and source")
	}
}

func TestProfilePUTAndCLIAliasSetShareTheConfigLock(t *testing.T) {
	s := newProfileServer(t)
	dir := filepath.Dir(s.config.Path)
	unlock, err := secure.Lock(t.Context(), dir, "config.lock")
	if err != nil {
		t.Fatal(err)
	}
	var release sync.Once
	t.Cleanup(func() { release.Do(unlock) })
	puts, commands := make(chan int, 1), make(chan int, 1)
	started := make(chan struct{}, 2)
	raw := string(profileFixture(t, "put_valid"))
	go func() {
		started <- struct{}{}
		puts <- s.request(http.MethodPut, profilePath, raw, profileMedia, true).Code
	}()
	go func() {
		started <- struct{}{}
		commands <- cli.Run(t.Context(), []string{"--state-dir", dir, "config", "set", "sport_alias.KICKBOXING", "BOXING"}, nil, io.Discard, io.Discard, cli.Options{Vault: s.settings.Store.Vault})
	}()
	<-started
	<-started
	select {
	case <-puts:
		t.Fatal("PUT completed while config.lock was held")
	case <-commands:
		t.Fatal("CLI write completed while config.lock was held")
	case <-time.After(100 * time.Millisecond):
	}
	release.Do(unlock)
	if status, exit := <-puts, <-commands; status != 200 || exit != 0 {
		t.Fatalf("PUT HTTP %d, CLI exit %d", status, exit)
	}
	values, err := s.config.Load()
	if err != nil || values.SportAliases["KICKBOXING"] != "BOXING" || values.Sex == nil || *values.Sex != "female" || values.ProfileConfirmedAt == nil {
		t.Fatal("concurrent config writes did not both survive", err)
	}
}
