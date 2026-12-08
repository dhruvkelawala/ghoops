package serve_test

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/cli"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func TestReportingZoneReadsLeaveEncryptedFilesUntouched(t *testing.T) {
	for _, tc := range []struct {
		zone         string
		exit, status int
	}{
		{"Europe/London", 2, http.StatusBadRequest},
		{"Asia/Singapore", 0, http.StatusOK},
	} {
		t.Run(tc.zone, func(t *testing.T) {
			now := time.Date(2026, 3, 10, 16, 5, 0, 0, time.UTC)
			s := newFixtureServer(t, "full", now)
			state, err := s.settings.Store.Load()
			if err != nil {
				t.Fatal(err)
			}
			state.Timezone = tc.zone
			if err := s.settings.Store.Save(state, now); err != nil {
				t.Fatal(err)
			}
			raw, err := os.ReadFile("../../fixtures/v2/activities/valid.json")
			if err != nil {
				t.Fatal(err)
			}
			upload, err := activities.DecodeUpload(raw)
			if err != nil {
				t.Fatal(err)
			}
			if _, _, err := s.store.Put(t.Context(), upload, now); err != nil {
				t.Fatal(err)
			}
			dir := s.store.Dir
			names := []string{"records-v2.enc", "activities-v2.enc"}
			stamp := now.Add(-time.Hour)
			before := make(map[string][]byte, len(names))
			for _, name := range names {
				path := filepath.Join(dir, name)
				if err := os.Chtimes(path, stamp, stamp); err != nil {
					t.Fatal(err)
				}
				if before[name], err = os.ReadFile(path); err != nil {
					t.Fatal(err)
				}
			}
			opts := cli.Options{Vault: s.store.Vault, Now: func() time.Time { return now }}
			assertZone := func(data []byte) {
				t.Helper()
				var envelope v2report.Envelope
				if err := json.Unmarshal(data, &envelope); err != nil || envelope.Version != 3 || envelope.Timezone != tc.zone {
					t.Fatalf("body reporting zone = %q (schema %d), %v", envelope.Timezone, envelope.Version, err)
				}
			}
			for _, kind := range []string{"status", "day", "snapshot"} {
				var stdout, stderr bytes.Buffer
				if code := cli.Run(t.Context(), []string{"--state-dir", dir, kind}, nil, &stdout, &stderr, opts); code != 0 {
					t.Fatalf("%s exit %d: %s", kind, code, stderr.String())
				}
				assertZone(stdout.Bytes())
				w := s.request("GET", "/v2/"+kind, "", "", true)
				if w.Code != http.StatusOK {
					t.Fatalf("GET %s: HTTP %d", kind, w.Code)
				}
				assertZone(w.Body.Bytes())
			}
			var stdout, stderr bytes.Buffer
			code := cli.Run(t.Context(), []string{"--state-dir", dir, "day", "--date", "2026-03-11"}, nil, &stdout, &stderr, opts)
			if code != tc.exit {
				t.Fatalf("CLI next civil date exit = %d, want %d", code, tc.exit)
			}
			w := s.request("GET", "/v2/day?date=2026-03-11", "", "", true)
			if w.Code != tc.status {
				t.Fatalf("HTTP next civil date = %d, want %d", w.Code, tc.status)
			}
			assertZone(w.Body.Bytes())
			if code == 0 {
				assertZone(stdout.Bytes())
			} else {
				assertZone(stderr.Bytes())
			}
			unauthorized := s.request("GET", "/v2/status", "", "", false)
			var body map[string]json.RawMessage
			if unauthorized.Code != http.StatusUnauthorized || json.Unmarshal(unauthorized.Body.Bytes(), &body) != nil || string(body["timezone"]) != "null" {
				t.Fatal("a response built before store access must have a null zone")
			}
			for _, name := range names {
				path := filepath.Join(dir, name)
				data, err := os.ReadFile(path)
				if err != nil || !bytes.Equal(data, before[name]) {
					t.Fatalf("%s changed during reads: %v", name, err)
				}
				info, err := os.Stat(path)
				if err != nil || !info.ModTime().Equal(stamp) {
					t.Fatalf("%s modification time changed during reads: %v", name, err)
				}
			}
		})
	}
}

func TestSleepEditEndMustStayOnItsReportingDate(t *testing.T) {
	for _, tc := range []struct{ zone, midnight string }{
		{"Europe/London", "2026-03-11T00:00:00Z"},
		{"Asia/Singapore", "2026-03-10T16:00:00Z"},
	} {
		t.Run(tc.zone, func(t *testing.T) {
			midnight, err := time.Parse(time.RFC3339, tc.midnight)
			if err != nil {
				t.Fatal(err)
			}
			s := newFixtureServer(t, "full", midnight.Add(12*time.Hour))
			start := midnight.Add(-8 * time.Hour).Format(time.RFC3339)
			end := midnight.Add(10 * time.Minute).Format(time.RFC3339)
			state := store2.Empty()
			state.Timezone = tc.zone
			state.Records = append(state.Records, testutil.Record(t, "sleep", "reconciled", "2026-03-11", fmt.Sprintf(
				`{"sleep":{"interval":{"startTime":%q,"endTime":%q},"metadata":{"mainSleep":true},"stages":[{"startTime":%q,"endTime":%q,"type":"ASLEEP"}]}}`, start, end, start, end)))
			if err := s.settings.Store.Save(state, s.now); err != nil {
				t.Fatal(err)
			}
			for _, edit := range []struct {
				minutes, status int
				field           string
			}{{-5, 400, "end"}, {5, 200, ""}} {
				body := fmt.Sprintf(`{"start":%q,"end":%q,"if_updated_at":null}`, start, midnight.Add(time.Duration(edit.minutes)*time.Minute).Format(time.RFC3339))
				assertEditStatus(t, s.request("PUT", "/v2/sleep-edits/2026-03-11", body, "application/json", true), edit.status, edit.field)
			}
		})
	}
}
