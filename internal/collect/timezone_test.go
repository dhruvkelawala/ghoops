package collect_test

import (
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/collect"
	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func instant(t *testing.T, text string) time.Time {
	t.Helper()
	at, err := time.Parse(time.RFC3339, text)
	if err != nil {
		t.Fatal(err)
	}
	return at
}

func TestCollectKeysAtReportingMidnight(t *testing.T) {
	for _, tc := range []struct {
		name, midnight string
	}{
		{"Europe/London", "2026-03-11T00:00:00Z"},
		{"Asia/Singapore", "2026-03-10T16:00:00Z"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			p := syntheticProvider(t, "", 0, 0)
			midnight := instant(t, tc.midnight)
			providerZone := "Europe/London"
			if tc.name == providerZone {
				providerZone = "Asia/Singapore"
			}
			base := p.server.Config.Handler
			p.server.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				switch {
				case strings.HasSuffix(r.URL.Path, "/settings"):
					fmt.Fprintf(w, `{"timeZone":%q}`, providerZone)
				case strings.Contains(r.URL.Path, "/sleep/"):
					fmt.Fprintf(w, `{"dataPoints":[{"sleep":{"interval":{"startTime":%q,"endTime":%q},"metadata":{"mainSleep":true}}},{"sleep":{"interval":{"startTime":%q,"endTime":%q},"metadata":{"mainSleep":true}}}]}`,
						midnight.Add(-6*time.Hour).Format(time.RFC3339), midnight.Add(-time.Minute).Format(time.RFC3339),
						midnight.Add(-5*time.Hour).Format(time.RFC3339), tc.midnight)
				case strings.Contains(r.URL.Path, "/exercise/"):
					fmt.Fprintf(w, `{"dataPoints":[{"name":"users/synthetic/dataTypes/exercise/dataPoints/7000000000000000001","exercise":{"exerciseType":"WALKING","interval":{"startTime":%q,"endTime":%q}}}]}`,
						midnight.Add(-2*time.Minute).Format(time.RFC3339), midnight.Add(30*time.Minute).Format(time.RFC3339))
				case strings.Contains(r.URL.Path, "/daily-resting-heart-rate/"):
					fmt.Fprint(w, `{"dataPoints":[{"dailyRestingHeartRate":{"date":{"year":2026,"month":3,"day":10},"beatsPerMinute":56}}]}`)
				default:
					base.ServeHTTP(w, r)
				}
			})
			store := store2.Store{Dir: testutil.Dir(t), Vault: &testutil.Vault{}}
			state := store2.Empty()
			state.Timezone = tc.name
			now := midnight.Add(12 * time.Hour)
			if err := store.Save(state, now); err != nil {
				t.Fatal(err)
			}
			result, err := collect.Run(t.Context(), store, p.client, syntheticManager(t, store), collect.Options{
				Range: &collect.DateRange{From: "2026-03-10", To: "2026-03-11"},
				Now:   func() time.Time { return now },
			})
			if err != nil || result.Timezone != tc.name {
				t.Fatalf("collect timezone = %q, error = %v", result.Timezone, err)
			}
			state, err = store.Load()
			if err != nil {
				t.Fatal(err)
			}
			var sleeps, exercises []string
			other := []health.Record{}
			for _, record := range state.Records {
				switch record.Type {
				case "sleep":
					sleeps = append(sleeps, record.Date)
				case "exercise":
					exercises = append(exercises, record.Date)
					other = append(other, record)
				default:
					other = append(other, record)
				}
			}
			if !reflect.DeepEqual(sleeps, []string{"2026-03-10", "2026-03-11"}) || !reflect.DeepEqual(exercises, []string{"2026-03-10"}) {
				t.Fatalf("stored sleep dates %v and exercise dates %v", sleeps, exercises)
			}
			if len(state.HRMinutes) != 2 {
				t.Fatalf("stored %d heart-rate days", len(state.HRMinutes))
			}
			dates := []string{"2026-03-10", "2026-03-11"}
			for i, want := range []time.Time{midnight.Add(-time.Minute), midnight} {
				day := &state.HRMinutes[i]
				if day.Date != dates[i] {
					t.Fatalf("heart-rate day %d = %s", i, day.Date)
				}
				for _, sample := range day.Windows {
					if sample.Start == want.Unix() {
						day.Windows = []store2.Minute{sample}
						break
					}
				}
				if len(day.Windows) != 1 || day.Windows[0].Start != want.Unix() {
					t.Fatalf("heart-rate day %s lacks its midnight-edge sample", day.Date)
				}
			}
			// With neither sleep session, the typical-wake cycle spans both stored minute windows.
			state.Records = other
			cfg := config.Defaults()
			maximum := 190
			cfg.MaxHR = &maximum
			engine, err := score.New(state, now, cfg)
			if err != nil {
				t.Fatal(err)
			}
			strain := engine.Strain("2026-03-10")
			if strain.Covered == nil || *strain.Covered != 2 {
				t.Fatal("both midnight-edge minutes must count in the same cycle")
			}
			workouts := engine.Workouts("2026-03-10", false)
			if len(workouts) != 1 || !workouts[0].Start.Equal(midnight.Add(-2*time.Minute)) {
				t.Fatal("cross-midnight exercise must appear in the cycle containing its start")
			}
		})
	}
}

func TestLondonCollectFixtureKeys(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/inputs/store_full.json")
	if err != nil {
		t.Fatal(err)
	}
	var state store2.State2
	if err := json.Unmarshal(raw, &state); err != nil {
		t.Fatal(err)
	}
	store := store2.Store{Dir: testutil.Dir(t), Vault: &testutil.Vault{}}
	now := instant(t, "2026-03-10T14:30:00Z")
	if err := store.Save(state, now); err != nil {
		t.Fatal(err)
	}
	p := syntheticProvider(t, "", 0, 0)
	if _, err := collect.Run(t.Context(), store, p.client, syntheticManager(t, store), collect.Options{Now: func() time.Time { return now }}); err != nil {
		t.Fatal(err)
	}
	after, err := store.Load()
	if err != nil {
		t.Fatal(err)
	}
	var keys []string
	for _, row := range after.Records {
		keys = append(keys, "record/"+row.Type+"/"+row.Stream+"/"+row.Date)
	}
	for _, day := range after.HRMinutes {
		keys = append(keys, "minute/"+day.Date)
	}
	for _, day := range after.DailyRollups {
		keys = append(keys, "daily/"+day.Type+"/"+day.Date)
	}
	for _, row := range after.Coverage {
		keys = append(keys, fmt.Sprintf("coverage/%s/%s/%s/%s/%d/%s", row.Type, row.Stream, row.Date, row.Status, row.Count, row.Error))
	}
	run := after.Runs[len(after.Runs)-1]
	keys = append(keys, fmt.Sprintf("run/%s/%s/%t/%d/%v", run.Pass, run.Status, run.CoreComplete, run.Requests, run.FailedStreams))
	if got, want := fmt.Sprintf("%x", sha256.Sum256([]byte(strings.Join(keys, "\n")))), "5d9fa9d7856032a2ceb91ea82987bf75c5578ee18fd0f3ba34ee369c284cfb5a"; got != want {
		t.Fatalf("London stored keys, coverage and run digest = %s, want %s", got, want)
	}
}
