package cli_test

import (
	"bytes"
	"encoding/json"
	"io"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/cli"
	"github.com/dhruvkelawala/ghoops/internal/secure"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func TestFirstCollectChoosesZoneBeforeOtherGoogleRequests(t *testing.T) {
	now := time.Date(2026, 3, 10, 16, 5, 0, 0, time.UTC)
	for _, tc := range []struct {
		name, settings string
		status, exit   int
	}{
		{"singapore", `{"timeZone":"Asia/Singapore"}`, 200, 0},
		{"permission_missing", "", 403, 1},
		{"invalid_zone", `{"timeZone":"Local"}`, 200, 1},
		{"missing_zone", `{}`, 200, 1},
	} {
		t.Run(tc.name, func(t *testing.T) {
			dir, vault := testutil.Dir(t), &testutil.Vault{}
			if err := vault.Set(secure.Service(dir)+".oauth", syntheticSession(t, syntheticOwner)); err != nil {
				t.Fatal(err)
			}
			var requests []string
			var mu sync.Mutex
			var start, end string
			opts := syntheticCollection(t, dir, vault, now, func(w http.ResponseWriter, r *http.Request) {
				mu.Lock()
				defer mu.Unlock()
				requests = append(requests, r.URL.Path)
				switch r.URL.Path {
				case "/v4/users/me/settings":
					w.WriteHeader(tc.status)
					_, _ = io.WriteString(w, tc.settings)
				case "/v4/users/me/dataTypes/heart-rate/dataPoints:rollUp":
					var body struct {
						Range struct {
							Start string `json:"startTime"`
							End   string `json:"endTime"`
						}
					}
					if err := json.NewDecoder(r.Body).Decode(&body); err != nil {
						t.Error(err)
					}
					start, end = body.Range.Start, body.Range.End
					_, _ = io.WriteString(w, `{}`)
				default:
					_, _ = io.WriteString(w, `{}`)
				}
			})
			code, stdout, stderr := run(t, []string{"--state-dir", dir, "collect", "--days", "1", "--quiet"}, opts)
			if code != tc.exit {
				t.Fatalf("collect exited %d, want %d: %s", code, tc.exit, stderr)
			}
			mu.Lock()
			defer mu.Unlock()
			settings := "/v4/users/me/settings"
			if len(requests) == 0 || requests[0] != settings {
				t.Fatal("first request must read Google settings")
			}
			if tc.exit != 0 {
				var body v2report.ErrorBody
				if len(requests) != 1 || len(stdout) != 0 || json.Unmarshal([]byte(stderr), &body) != nil ||
					body.Version != 3 || body.Timezone != nil || body.Error == nil || body.Error.Code != "timezone_unknown" ||
					body.Error.Message != "Set your time zone first: ghoops timezone set <Area/City>." {
					t.Fatalf("unexpected missing-zone error: %s", stderr)
				}
				if _, err := os.Stat(filepath.Join(dir, "records-v2.enc")); !os.IsNotExist(err) {
					t.Fatal("collect saved a store without a zone", err)
				}
				return
			}
			if start != "2026-03-10T16:00:00Z" || end != "2026-03-11T16:00:00Z" {
				t.Fatalf("Singapore request bounds = %s to %s", start, end)
			}
			for _, request := range requests[1:] {
				if request == settings {
					t.Fatal("collection fetched initial settings twice")
				}
			}
			var body v2report.Collect
			if err := json.Unmarshal([]byte(stdout), &body); err != nil || body.Timezone != "Asia/Singapore" ||
				body.From != "2026-03-11" || body.Until != "2026-03-12" || body.Requests != len(requests) {
				t.Fatalf("wrong collect body: %s", stdout)
			}
			stored, err := (store2.Store{Dir: dir, Vault: vault}).Load()
			if err != nil || stored.Timezone != "Asia/Singapore" || len(stored.HRMinutes) != 1 || stored.HRMinutes[0].Date != "2026-03-11" {
				t.Fatalf("store did not use Singapore dates: %v", err)
			}
		})
	}
}

func TestTimezoneShowAndSetAreLocalAndPreserveDatedStores(t *testing.T) {
	now := time.Date(2026, 3, 10, 14, 30, 0, 0, time.UTC)
	dir, vault := testutil.Dir(t), &testutil.Vault{}
	opts := syntheticCollection(t, dir, vault, now, func(w http.ResponseWriter, r *http.Request) {
		t.Error("timezone command contacted the network")
		w.WriteHeader(http.StatusInternalServerError)
	})
	store := store2.Store{Dir: dir, Vault: vault}
	path := filepath.Join(dir, "records-v2.enc")
	timezone := func(args ...string) v2report.Timezone {
		t.Helper()
		code, stdout, stderr := run(t, append([]string{"--state-dir", dir, "timezone", "--json"}, args...), opts)
		var body v2report.Timezone
		if code != 0 || json.Unmarshal([]byte(stdout), &body) != nil || body.Version != 3 || body.Kind != "timezone" {
			t.Fatalf("timezone %v exited %d: %s %s", args, code, stdout, stderr)
		}
		return body
	}
	initial := timezone("show")
	if initial.StorePresent || initial.Timezone != nil || initial.ProviderTimezone != nil || initial.ZonesMatch != nil || initial.Changed != nil {
		t.Fatal("timezone show claimed a zone before a store existed")
	}
	if _, err := os.Stat(path); !os.IsNotExist(err) {
		t.Fatal("timezone show created a store", err)
	}
	code, _, stderr := run(t, []string{"--state-dir", dir, "timezone", "set", "Local"}, opts)
	if code != 2 || !strings.Contains(stderr, "invalid zone") {
		t.Fatalf("invalid local zone exited %d: %s", code, stderr)
	}
	for _, name := range []string{"Asia/Calcutta", "Asia/Singapore"} {
		body := timezone("set", name)
		if body.Timezone == nil || *body.Timezone != name || body.ZonesMatch != nil || body.Changed == nil || !*body.Changed || !body.StorePresent {
			t.Fatalf("did not set %s in the empty store", name)
		}
	}
	state, err := store.Load()
	if err != nil {
		t.Fatal(err)
	}
	state.Synthetic = true
	state.User["settings"] = store2.UserResource{Status: "ok", Body: json.RawMessage(`{"timeZone":"Asia/Singapore"}`)}
	state.HRMinutes = []store2.MinuteDay{{Date: "2026-03-10"}}
	if err := store.Save(state, now); err != nil {
		t.Fatal(err)
	}
	fixture, err := os.ReadFile("../../fixtures/v2/commands/timezone_show.json")
	if err != nil {
		t.Fatal(err)
	}
	before, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if err := os.Chtimes(path, now, now); err != nil {
		t.Fatal(err)
	}
	testutil.CompareJSON(t, timezone("show"), fixture, true)
	same := timezone("set", "Asia/Singapore")
	if same.Changed == nil || *same.Changed {
		t.Fatal("setting the same zone must report no change")
	}
	code, _, stderr = run(t, []string{"--state-dir", dir, "timezone", "set", "Europe/London"}, opts)
	if code != 2 || !strings.Contains(stderr, "ghoops can't change the zone of a store that holds data yet.") {
		t.Fatalf("changing a populated store exited %d: %s", code, stderr)
	}
	after, err := os.ReadFile(path)
	if err != nil || !bytes.Equal(before, after) {
		t.Fatalf("command rewrote a populated store: %v", err)
	}
	info, err := os.Stat(path)
	if err != nil || !info.ModTime().Equal(now) {
		t.Fatal("command changed the store modification time", err)
	}
	opts = cli.Options{Vault: vault, Now: func() time.Time { return now }}
	code, stdout, stderr := run(t, []string{"--state-dir", dir, "timezone", "show"}, opts)
	if code != 0 || stdout != "Time zone: Asia/Singapore (Google Health: Asia/Singapore).\n" {
		t.Fatalf("text timezone command exited %d: %s %s", code, stdout, stderr)
	}
}
