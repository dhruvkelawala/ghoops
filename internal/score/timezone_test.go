package score_test

import (
	"encoding/json"
	"fmt"
	"reflect"
	"strings"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func TestScoreCycleUsesElapsedMinutesAndConsistencyUsesWallClock(t *testing.T) {
	for _, tc := range []struct {
		zone, change string
		minutes      int
	}{
		{"Europe/London", "2026-03-29", 1380},
		{"Europe/London", "2026-10-25", 1500},
		{"Asia/Singapore", "2026-03-29", 1440},
		{"Asia/Singapore", "2026-10-25", 1440},
	} {
		t.Run(tc.zone+"/"+tc.change, func(t *testing.T) {
			loc, err := time.LoadLocation(tc.zone)
			if err != nil {
				t.Fatal(err)
			}
			change, err := time.ParseInLocation(time.DateOnly, tc.change, loc)
			if err != nil {
				t.Fatal(err)
			}
			state := store2.Empty()
			state.Timezone = tc.zone
			for delta := -8; delta <= 1; delta++ {
				day := change.AddDate(0, 0, delta)
				previous := day.AddDate(0, 0, -1)
				start := time.Date(previous.Year(), previous.Month(), previous.Day(), 23, 0, 0, 0, loc).UTC().Format(time.RFC3339)
				end := time.Date(day.Year(), day.Month(), day.Day(), 7, 0, 0, 0, loc).UTC().Format(time.RFC3339)
				record := testutil.Record(t, "sleep", "reconciled", day.Format(time.DateOnly), fmt.Sprintf(
					`{"sleep":{"interval":{"startTime":%q,"endTime":%q},"metadata":{"mainSleep":true},"stages":[{"startTime":%q,"endTime":%q,"type":"ASLEEP"}]}}`, start, end, start, end))
				state.Records = append(state.Records, record)
			}
			eve := change.AddDate(0, 0, -1)
			state.Records = append(state.Records, testutil.Record(t, "daily-resting-heart-rate", "raw", eve.Format(time.DateOnly), fmt.Sprintf(
				`{"dailyRestingHeartRate":{"date":{"year":%d,"month":%d,"day":%d},"beatsPerMinute":56}}`, eve.Year(), eve.Month(), eve.Day())))
			cfg := config.Defaults()
			maximum := 190
			cfg.MaxHR = &maximum
			e := engine(t, state, change.AddDate(0, 0, 2).UTC().Format(time.RFC3339), cfg)
			cycle := e.Cycle(eve.Format(time.DateOnly))
			strain := e.Strain(eve.Format(time.DateOnly))
			if cycle.Status != "closed" || cycle.End == nil || cycle.End.Sub(cycle.Start) != time.Duration(tc.minutes)*time.Minute || strain.Expected == nil || *strain.Expected != tc.minutes {
				t.Fatalf("cycle %v and strain expected minutes %v, want %d", cycle, strain.Expected, tc.minutes)
			}
			consistency := e.Sleep(tc.change).Consistency
			if consistency.Value == nil || *consistency.Value != 100 {
				t.Fatalf("fixed bedtime and wake time yielded %v consistency", consistency)
			}
		})
	}
}

func TestTypicalWakeChoosesJumpAndRepeatedTimeInReportingZone(t *testing.T) {
	for _, tc := range []struct{ zone, date, want string }{
		{"Europe/London", "2026-03-29", "2026-03-29T01:00:00Z"},
		{"Europe/London", "2026-10-25", "2026-10-25T01:30:00Z"},
		{"Asia/Singapore", "2026-03-29", "2026-03-28T17:30:00Z"},
		{"Asia/Singapore", "2026-10-25", "2026-10-24T17:30:00Z"},
	} {
		t.Run(tc.zone+"/"+tc.date, func(t *testing.T) {
			loc, err := time.LoadLocation(tc.zone)
			if err != nil {
				t.Fatal(err)
			}
			target, err := time.ParseInLocation(time.DateOnly, tc.date, loc)
			if err != nil {
				t.Fatal(err)
			}
			state := store2.Empty()
			state.Timezone = tc.zone
			for k := 1; k <= 3; k++ {
				day := target.AddDate(0, 0, -k)
				wake := time.Date(day.Year(), day.Month(), day.Day(), 1, 30, 0, 0, loc)
				state.Records = append(state.Records, testutil.Record(t, "sleep", "reconciled", day.Format(time.DateOnly), fmt.Sprintf(
					`{"sleep":{"interval":{"startTime":%q,"endTime":%q},"metadata":{"mainSleep":true}}}`,
					wake.Add(-6*time.Hour).UTC().Format(time.RFC3339), wake.UTC().Format(time.RFC3339))))
			}
			now := target.AddDate(0, 0, 2).UTC().Format(time.RFC3339)
			cycle := engine(t, state, now, config.Defaults()).Cycle(tc.date)
			if cycle.StartSource != "typical_wake_fallback" || cycle.Start.Format(time.RFC3339) != tc.want {
				t.Fatalf("cycle starts at %s from %s, want %s from the fallback", cycle.Start, cycle.StartSource, tc.want)
			}
		})
	}
}

func TestRecoveryOnlyWithholdsNightsWhoseProviderDateDiffers(t *testing.T) {
	const reportingDate = "2026-01-14"
	const followingDate = "2026-01-15"
	makeState := func(zone string, secondNight bool) store2.State2 {
		state := store2.Empty()
		state.Timezone = zone
		state.User["settings"] = store2.UserResource{Status: "ok", Body: json.RawMessage(`{"timeZone":"Asia/Singapore"}`)}
		for day := 1; day <= 15; day++ {
			date := fmt.Sprintf("2026-01-%02d", day)
			state.Records = append(state.Records,
				testutil.Record(t, "daily-heart-rate-variability", "raw", date, fmt.Sprintf(
					`{"dailyHeartRateVariability":{"date":{"year":2026,"month":1,"day":%d},"averageHeartRateVariabilityMilliseconds":%d,"nonRemHeartRateBeatsPerMinute":54}}`, day, 35+day)),
				testutil.Record(t, "daily-resting-heart-rate", "raw", date, fmt.Sprintf(
					`{"dailyRestingHeartRate":{"date":{"year":2026,"month":1,"day":%d},"beatsPerMinute":56}}`, day)))
		}
		state.Records = append(state.Records, testutil.Record(t, "sleep", "reconciled", reportingDate,
			`{"sleep":{"interval":{"startTime":"2026-01-13T18:10:00Z","endTime":"2026-01-14T00:10:00Z"},"metadata":{"mainSleep":true},"summary":{"minutesAsleep":360},"stages":[{"startTime":"2026-01-13T18:10:00Z","endTime":"2026-01-14T00:10:00Z","type":"ASLEEP"}]}}`))
		if secondNight {
			date := followingDate
			if zone == "Europe/London" {
				date = reportingDate
			}
			state.Records = append(state.Records, testutil.Record(t, "sleep", "reconciled", date,
				`{"sleep":{"interval":{"startTime":"2026-01-14T16:50:00Z","endTime":"2026-01-14T23:50:00Z"},"metadata":{"mainSleep":true},"summary":{"minutesAsleep":420},"stages":[{"startTime":"2026-01-14T16:50:00Z","endTime":"2026-01-14T23:50:00Z","type":"ASLEEP"}]}}`))
		}
		return state
	}
	const now = "2026-01-16T12:00:00Z"
	cfg := config.Defaults()
	maximum := 190
	cfg.MaxHR = &maximum
	singapore := engine(t, makeState("Asia/Singapore", true), now, cfg)
	for _, night := range []struct {
		date, wake string
		hrv        float64
	}{
		{reportingDate, "2026-01-14T00:10:00Z", 49},
		{followingDate, "2026-01-14T23:50:00Z", 50},
	} {
		cycle, recovery := singapore.Cycle(night.date), singapore.Recovery(night.date)
		if cycle.Start.Format(time.RFC3339) != night.wake || recovery.Value == nil || recovery.Inputs.HRV == nil || *recovery.Inputs.HRV != night.hrv {
			t.Fatalf("Singapore night %s did not join its main sleep and provider reading", night.date)
		}
	}
	londonState := makeState("Europe/London", true)
	london := engine(t, londonState, now, cfg)
	if london.Cycle(reportingDate).Start.Format(time.RFC3339) != "2026-01-14T23:50:00Z" {
		t.Fatal("London must choose the longer of the two sleeps on Jan 14")
	}
	recovery := london.Recovery(reportingDate)
	if recovery.Value != nil || recovery.Components != nil || recovery.Status != "unavailable" ||
		recovery.Reason == nil || *recovery.Reason != "timezone_mismatch" || len(recovery.Missing) == 0 || recovery.Missing[0] != "timezone_mismatch" {
		t.Fatalf("date-mismatched night produced unexpected Recovery: %+v", recovery)
	}
	currentState := makeState("Europe/London", true)
	removeDate(&currentState, "daily-heart-rate-variability", reportingDate)
	current := engine(t, currentState, "2026-01-14T23:55:00Z", cfg).Recovery(reportingDate)
	if current.Status != "unavailable" || current.Reason == nil || *current.Reason != "timezone_mismatch" {
		t.Fatal("a known mismatch must stay unavailable even while today's readings are missing")
	}
	recovery = london.Recovery(followingDate)
	if recovery.Reason == nil || *recovery.Reason != "no_sleep" {
		t.Fatal("London Jan 15 must still report no_sleep")
	}
	var flagFound bool
	for _, flag := range london.Flags(reportingDate, london.Vitals(reportingDate)) {
		if flag.Code == "provider_timezone_mismatch" && flag.Severity == "attention" &&
			strings.Contains(flag.Message, "Asia/Singapore") && strings.Contains(flag.Message, "Europe/London") {
			flagFound = true
		}
	}
	if !flagFound {
		t.Fatal("timezone flag did not name both zones")
	}
	londonState.User["settings"] = store2.UserResource{Status: "permission_missing"}
	unknown := engine(t, londonState, now, cfg)
	if unknown.ProviderTimezone() != nil || unknown.Recovery(reportingDate).Value == nil ||
		!reflect.DeepEqual(unknown.Vitals(reportingDate), london.Vitals(reportingDate)) ||
		!reflect.DeepEqual(unknown.Sleep(reportingDate), london.Sleep(reportingDate)) ||
		!reflect.DeepEqual(unknown.Strain(reportingDate), london.Strain(reportingDate)) {
		t.Fatal("zone mismatch affected output outside Recovery or unavailable settings triggered the guard")
	}
	sameWake := engine(t, makeState("Europe/London", false), now, cfg)
	if sameWake.Recovery(reportingDate).Value == nil {
		t.Fatal("a wake on the same civil date in both zones must keep Recovery")
	}
}
