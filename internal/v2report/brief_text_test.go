package v2report_test

import (
	"encoding/json"
	"net/url"
	"os"
	"strings"
	"testing"
	"time"
	"unicode/utf8"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func TestBriefTextGoldens(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/inputs/store_full.json")
	if err != nil {
		t.Fatal(err)
	}
	var state store2.State2
	if err := json.Unmarshal(raw, &state); err != nil {
		t.Fatal(err)
	}
	now, _ := time.Parse(time.RFC3339, "2026-03-10T14:30:00Z")
	options := v2report.Options{
		Auth:              v2report.Auth{Authorized: true, State: "authorized", Refreshable: true, Missing: []string{}},
		ScheduleInstalled: true,
		Server:            v2report.Server{Version: "0.2.0", Revision: "synthetic", ProfileID: fixturePointer(fixtureProfileID), HostName: fixturePointer("Studio")},
	}
	b, err := v2report.New(state, now, config.Defaults(), options)
	if err != nil {
		t.Fatal(err)
	}
	cases := []struct {
		file   string
		query  string
		noNote bool
		part   string
	}{
		{"brief_full_text.txt", "date=2026-03-10&include_values=true", false, "morning"},
		{"brief_full_text_no_note.txt", "date=2026-03-10&include_values=true", true, "morning"},
		{"brief_full_evening_text.txt", "date=2026-03-10&part=evening&include_values=true", false, "evening"},
		{"brief_full_evening_text_no_note.txt", "date=2026-03-10&part=evening&include_values=true", true, "evening"},
		{"brief_week_text.txt", "date=2026-03-08&part=week&include_values=true", false, "week"},
	}
	for _, tc := range cases {
		t.Run(tc.file, func(t *testing.T) {
			params, _ := url.ParseQuery(tc.query)
			body, err := b.Build("brief", params)
			if err != nil {
				t.Fatal(err)
			}
			got := v2report.FormatBriefTextWithOptions(body.(v2report.Brief), v2report.BriefTextOptions{NoNote: tc.noNote})
			path := "../../fixtures/v2/" + tc.file
			if *updateGoldens {
				if err := os.WriteFile(path, []byte(got), 0644); err != nil {
					t.Fatal(err)
				}
			}
			wantBytes, err := os.ReadFile(path)
			if err != nil {
				t.Fatal(err)
			}
			if got != string(wantBytes) {
				t.Fatalf("mismatch for %s:\ngot:\n%s\nwant:\n%s", tc.file, got, string(wantBytes))
			}
			assertBriefTextShape(t, got, tc.part, true, 120)
		})
	}
}

func TestBriefTextLineLengthOnAllFixtureStores(t *testing.T) {
	now, _ := time.Parse(time.RFC3339, "2026-03-10T14:30:00Z")
	for _, input := range []string{"full", "calibrating", "no_sleep", "new_user"} {
		raw, err := os.ReadFile("../../fixtures/v2/inputs/store_" + input + ".json")
		if err != nil {
			t.Fatal(err)
		}
		var state store2.State2
		if err := json.Unmarshal(raw, &state); err != nil {
			t.Fatal(err)
		}
		b, err := v2report.New(state, now, config.Defaults(), v2report.Options{})
		if err != nil {
			t.Fatal(err)
		}
		for _, part := range []string{"morning", "evening", "week"} {
			for _, noNote := range []bool{false, true} {
				name := input + "/" + part
				if noNote {
					name += "/no_note"
				}
				t.Run(name, func(t *testing.T) {
					body := b.Brief("2026-03-10", true, part)
					got := v2report.FormatBriefTextWithOptions(body, v2report.BriefTextOptions{NoNote: noNote})
					expectNote := !noNote || body.Synthetic || body.Freshness.Collected == nil || body.Freshness.CollectorStale || (body.Freshness.DeviceStale != nil && *body.Freshness.DeviceStale)
					assertBriefTextShape(t, got, part, expectNote, 120)
				})
			}
		}
	}
}

func assertBriefTextShape(t *testing.T, text, part string, expectNote bool, maxLineLen int) {
	t.Helper()
	if !utf8.ValidString(text) {
		t.Fatalf("output is not valid UTF-8: %q", text)
	}
	if !strings.HasSuffix(text, "\n") {
		t.Fatalf("output must end with newline: %q", text)
	}
	lines := strings.Split(strings.TrimSuffix(text, "\n"), "\n")
	maxLines := 5
	minLines := 1
	if part == "week" {
		maxLines = 6
	}
	if expectNote {
		minLines = 2
	}
	if len(lines) < minLines || len(lines) > maxLines {
		t.Fatalf("line count = %d, want %d..%d:\n%s", len(lines), minLines, maxLines, text)
	}
	if part != "week" && !strings.HasPrefix(lines[0], "Recovery ") {
		t.Fatalf("first line must start with Recovery: %q", lines[0])
	}
	if part == "week" {
		if findLine(text, "Tomorrow: ") == "" {
			t.Fatalf("week output must include Tomorrow line:\n%s", text)
		}
	}
	if expectNote && !strings.HasPrefix(lines[len(lines)-1], "Note: ") {
		t.Fatalf("last line must start with Note: %q", lines[len(lines)-1])
	}
	if !expectNote && strings.HasPrefix(lines[len(lines)-1], "Note: ") {
		t.Fatalf("unexpected Note line: %q", lines[len(lines)-1])
	}
	for i, line := range lines {
		if n := utf8.RuneCountInString(line); n > maxLineLen {
			t.Errorf("line %d exceeds %d chars (%d): %q", i+1, maxLineLen, n, line)
		}
	}
}

func sampleBrief(part string) v2report.Brief {
	now := time.Date(2026, 3, 10, 14, 30, 0, 0, time.UTC)
	collected := time.Date(2026, 3, 10, 14, 16, 2, 0, time.UTC)
	bedtime := time.Date(2026, 3, 10, 22, 24, 0, 0, time.UTC)
	return v2report.Brief{
		Envelope: v2report.Envelope{
			Version:     3,
			Kind:        "brief",
			Source:      "google_health_v4",
			GeneratedAt: now,
			Timezone:    "Europe/London",
		},
		Disclosure: "values",
		Part:       part,
		Date:       "2026-03-10",
		Freshness: v2report.BriefFreshness{
			Collected:      &collected,
			CollectorStale: false,
			DeviceStale:    fixturePointer(false),
		},
		Recovery: v2report.BriefRecovery{
			Status:              "ok",
			Band:                fixturePointer("high"),
			BriefRecoveryValues: &v2report.BriefRecoveryValues{Value: fixturePointer(77.0)},
		},
		Strain: v2report.BriefStrain{
			Status:            "in_progress",
			Band:              fixturePointer("moderate"),
			Confidence:        fixturePointer("high"),
			BriefStrainValues: &v2report.BriefStrainValues{Value: fixturePointer(13.0)},
		},
		Target: v2report.BriefTarget{
			Status:            "ok",
			Intent:            "maintain",
			Position:          fixturePointer("below"),
			BriefTargetValues: &v2report.BriefTargetValues{Low: fixturePointer(13.7), High: fixturePointer(16.7)},
		},
		Sleep: v2report.BriefSleep{
			Status:           "ok",
			Band:             fixturePointer("high"),
			BriefSleepValues: &v2report.BriefSleepValues{Performance: fixturePointer(93.0), Asleep: fixturePointer(437), Need: 450},
		},
		Plan: &v2report.BriefPlan{
			Status:          "ok",
			WakeSource:      "typical",
			BriefPlanValues: &v2report.BriefPlanValues{Need: 484, Bedtime: &bedtime},
		},
		Workouts: []v2report.BriefWorkout{
			{
				Kind:               "recorded",
				Category:           "combat",
				Type:               fixturePointer("KICKBOXING"),
				BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 60, Strain: fixturePointer(12.8)},
			},
		},
	}
}

func TestBriefTextSpecExamples(t *testing.T) {
	evening := sampleBrief("evening")
	wantEvening := strings.Join([]string{
		"Recovery 77% (high) · Strain 13.0 so far, below today's target 13.7–16.7",
		"Workouts: 1 recorded (Kickboxing 60 min, strain 12.8) · 0 detected",
		"Bed by 22:24 for 100% sleep (need 8 h 4 min)",
		"Tip: Strain is under target; an easy walk still fits, then wind down.",
		"Note: ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Synced 14:16.",
	}, "\n") + "\n"
	if got := v2report.FormatBriefText(evening); got != wantEvening {
		t.Fatalf("evening mismatch:\ngot:\n%s\nwant:\n%s", got, wantEvening)
	}

	morning := sampleBrief("morning")
	collected := time.Date(2026, 3, 10, 7, 2, 0, 0, time.UTC)
	morning.Freshness.Collected = &collected
	wantMorning := strings.Join([]string{
		"Recovery 77% (high) · Sleep 93% (7 h 17 min asleep)",
		"Target strain today 13.7–16.7 (maintain)",
		"Tip: Recovery is high; a harder session fits today.",
		"Note: ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Synced 07:02.",
	}, "\n") + "\n"
	if got := v2report.FormatBriefText(morning); got != wantMorning {
		t.Fatalf("morning mismatch:\ngot:\n%s\nwant:\n%s", got, wantMorning)
	}
}

func TestBriefTextEveningTipRules(t *testing.T) {
	cases := []struct {
		name   string
		mutate func(*v2report.Brief)
		want   string
	}{
		{
			name: "collector_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.CollectorStale = true
				b.Adverse = []string{"respiratory_rate"}
				b.Recovery.Band = fixturePointer("low")
			},
			want: "Tip: Data may be old; open the Fitbit app to sync.",
		},
		{
			name: "device_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.DeviceStale = fixturePointer(true)
				b.Adverse = []string{"hrv_rmssd"}
			},
			want: "Tip: Data may be old; open the Fitbit app to sync.",
		},
		{
			name: "vitals_adverse",
			mutate: func(b *v2report.Brief) {
				b.Adverse = []string{"respiratory_rate"}
				b.Recovery.Band = fixturePointer("low")
			},
			want: "Tip: Some overnight vitals were outside your usual range; take it easy tonight.",
		},
		{
			name: "recovery_low",
			mutate: func(b *v2report.Brief) {
				b.Recovery.Band = fixturePointer("low")
				b.Target.Position = fixturePointer("above")
			},
			want: "Tip: Recovery is low; protect your sleep tonight.",
		},
		{
			name: "position_above",
			mutate: func(b *v2report.Brief) {
				b.Target.Position = fixturePointer("above")
			},
			want: "Tip: Strain is over target; give tonight's sleep its full window.",
		},
		{
			name: "position_below",
			mutate: func(b *v2report.Brief) {
				b.Target.Position = fixturePointer("below")
			},
			want: "Tip: Strain is under target; an easy walk still fits, then wind down.",
		},
		{
			name: "on_track_with_bedtime",
			mutate: func(b *v2report.Brief) {
				b.Target.Position = fixturePointer("within")
			},
			want: "Tip: On track; aim for bed by 22:24.",
		},
		{
			name: "on_track_without_bedtime",
			mutate: func(b *v2report.Brief) {
				b.Target.Position = fixturePointer("within")
				b.Plan = nil
			},
			want: "Tip: On track.",
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			b := sampleBrief("evening")
			tc.mutate(&b)
			got := v2report.FormatBriefText(b)
			tip := findLine(got, "Tip: ")
			if tip != tc.want {
				t.Fatalf("tip = %q, want %q\nfull:\n%s", tip, tc.want, got)
			}
		})
	}
}

func TestBriefTextMorningTipRules(t *testing.T) {
	cases := []struct {
		name   string
		mutate func(*v2report.Brief)
		want   string
	}{
		{
			name: "collector_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.CollectorStale = true
				b.Adverse = []string{"hrv_rmssd"}
			},
			want: "Tip: Data may be old; open the Fitbit app to sync.",
		},
		{
			name: "device_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.DeviceStale = fixturePointer(true)
			},
			want: "Tip: Data may be old; open the Fitbit app to sync.",
		},
		{
			name: "vitals_adverse",
			mutate: func(b *v2report.Brief) {
				b.Adverse = []string{"skin_temp_deviation"}
				b.Recovery.Band = fixturePointer("low")
			},
			want: "Tip: Some overnight vitals were outside your usual range; take it easy today.",
		},
		{
			name: "recovery_low",
			mutate: func(b *v2report.Brief) {
				b.Recovery.Band = fixturePointer("low")
			},
			want: "Tip: Recovery is low; keep today light.",
		},
		{
			name: "recovery_medium",
			mutate: func(b *v2report.Brief) {
				b.Recovery.Band = fixturePointer("medium")
			},
			want: "Tip: Recovery is moderate; aim for the middle of your target.",
		},
		{
			name: "recovery_high",
			mutate: func(b *v2report.Brief) {
				b.Recovery.Band = fixturePointer("high")
			},
			want: "Tip: Recovery is high; a harder session fits today.",
		},
		{
			name: "no_band_omits_tip",
			mutate: func(b *v2report.Brief) {
				b.Recovery.Band = nil
				b.Recovery.Value = nil
				b.Recovery.Status = "unavailable"
				b.Recovery.Reason = fixturePointer("insufficient_baseline")
			},
			want: "",
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			b := sampleBrief("morning")
			tc.mutate(&b)
			got := v2report.FormatBriefText(b)
			tip := findLine(got, "Tip: ")
			if tip != tc.want {
				t.Fatalf("tip = %q, want %q\nfull:\n%s", tip, tc.want, got)
			}
		})
	}
}

func TestBriefTextRecoveryVariantsAndOmissions(t *testing.T) {
	t.Run("calibrating_recovery", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Recovery.Value = fixturePointer(76.0)
		b.Recovery.Calibrating = true
		got := v2report.FormatBriefText(b)
		if first := strings.Split(got, "\n")[0]; first != "Recovery 76% (high calibrating) · Sleep 93% (7 h 17 min asleep)" {
			t.Fatalf("first line = %q", first)
		}
	})

	t.Run("null_recovery_with_reason_and_missing_morning_lines", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Recovery.Value = nil
		b.Recovery.Band = nil
		b.Recovery.Status = "unavailable"
		b.Recovery.Reason = fixturePointer("insufficient_baseline")
		b.Sleep.Performance = nil
		b.Sleep.Asleep = nil
		b.Target.Low = nil
		b.Target.High = nil
		b.Target.Position = nil
		got := v2report.FormatBriefText(b)
		lines := strings.Split(strings.TrimSuffix(got, "\n"), "\n")
		if len(lines) != 2 {
			t.Fatalf("want 2 lines (Recovery and Note only), got %d:\n%s", len(lines), got)
		}
		if lines[0] != "Recovery — (unavailable: insufficient_baseline) · Sleep —" {
			t.Fatalf("line 0 = %q", lines[0])
		}
	})

	t.Run("evening_omissions_and_null_strain", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Recovery.Value = nil
		b.Recovery.Band = nil
		b.Recovery.Status = "pending"
		b.Recovery.Reason = fixturePointer("no_sleep")
		b.Strain.Value = nil
		b.Target.Position = nil
		b.Workouts = nil
		b.Plan = nil
		got := v2report.FormatBriefText(b)
		lines := strings.Split(strings.TrimSuffix(got, "\n"), "\n")
		if len(lines) != 3 {
			t.Fatalf("want 3 lines (Recovery, Tip, Note), got %d:\n%s", len(lines), got)
		}
		if lines[0] != "Recovery — (pending: no_sleep) · Strain —" {
			t.Fatalf("line 0 = %q", lines[0])
		}
		if lines[1] != "Tip: On track." {
			t.Fatalf("line 1 = %q", lines[1])
		}
	})

	t.Run("closed_strain_without_so_far_and_no_position", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Strain.Status = "ok"
		b.Target.Position = nil
		got := v2report.FormatBriefText(b)
		if first := strings.Split(got, "\n")[0]; first != "Recovery 77% (high) · Strain 13.0" {
			t.Fatalf("first line = %q", first)
		}
	})
}

func TestBriefTextWorkouts(t *testing.T) {
	t.Run("more_than_two_recorded_plus_goop_and_detected", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Workouts = []v2report.BriefWorkout{
			{Kind: "recorded", Category: "combat", Type: fixturePointer("KICKBOXING"), BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 60, Strain: fixturePointer(12.8)}},
			{Kind: "goop", Category: "strength", Type: fixturePointer("STRENGTH_TRAINING"), BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 45, Strain: fixturePointer(9.4)}},
			{Kind: "recorded", Category: "walking", Type: fixturePointer("WALKING"), BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 30, Strain: fixturePointer(4.2)}},
			{Kind: "detected", Category: "detected", BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 20, Strain: fixturePointer(5.1)}},
		}
		got := v2report.FormatBriefText(b)
		line := findLine(got, "Workouts: ")
		want := "Workouts: 3 recorded (Kickboxing 60 min, strain 12.8; Strength Training 45 min, strain 9.4; +1 more) · 1 detected"
		if line != want {
			t.Fatalf("workouts = %q, want %q", line, want)
		}
	})

	t.Run("detected_only", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Workouts = []v2report.BriefWorkout{
			{Kind: "detected", Category: "detected", BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 30, Strain: fixturePointer(6.0)}},
			{Kind: "detected", Category: "detected", BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 18, Strain: fixturePointer(3.5)}},
		}
		got := v2report.FormatBriefText(b)
		line := findLine(got, "Workouts: ")
		want := "Workouts: 0 recorded · 2 detected"
		if line != want {
			t.Fatalf("workouts = %q, want %q", line, want)
		}
	})

	t.Run("recorded_nil_strain", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Workouts = []v2report.BriefWorkout{
			{Kind: "recorded", Category: "cardio", Type: fixturePointer("HIIT"), BriefWorkoutValues: &v2report.BriefWorkoutValues{Elapsed: 25, Strain: nil}},
		}
		got := v2report.FormatBriefText(b)
		line := findLine(got, "Workouts: ")
		want := "Workouts: 1 recorded (HIIT 25 min, strain —) · 0 detected"
		if line != want {
			t.Fatalf("workouts = %q, want %q", line, want)
		}
	})
}

func TestBriefTextNotesAndTimezones(t *testing.T) {
	t.Run("stale_same_day", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Freshness.CollectorStale = true
		got := v2report.FormatBriefText(b)
		want := "Note: ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Stale, last sync 14:16."
		if note := findLine(got, "Note: "); note != want {
			t.Fatalf("note = %q, want %q", note, want)
		}
	})

	t.Run("device_stale_different_day", func(t *testing.T) {
		b := sampleBrief("evening")
		yesterday := time.Date(2026, 3, 9, 21, 40, 0, 0, time.UTC)
		b.Freshness.Collected = &yesterday
		b.Freshness.DeviceStale = fixturePointer(true)
		got := v2report.FormatBriefText(b)
		want := "Note: ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Stale, last sync 2026-03-09 21:40."
		if note := findLine(got, "Note: "); note != want {
			t.Fatalf("note = %q, want %q", note, want)
		}
	})

	t.Run("null_collected_at", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Freshness.Collected = nil
		b.Freshness.CollectorStale = true
		got := v2report.FormatBriefText(b)
		want := "Note: ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Not synced yet."
		if note := findLine(got, "Note: "); note != want {
			t.Fatalf("note = %q, want %q", note, want)
		}
	})

	t.Run("synthetic_flag_prefixes_note", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Synthetic = true
		got := v2report.FormatBriefText(b)
		want := "Note: Synthetic data. ghoops estimates, not medical advice. Strain uses Banister's formula, not WHOOP's. Synced 14:16."
		if note := findLine(got, "Note: "); note != want {
			t.Fatalf("note = %q, want %q", note, want)
		}
	})

	t.Run("timezone_conversion_for_bedtime_and_sync", func(t *testing.T) {
		b := sampleBrief("evening")
		b.Timezone = "America/New_York" // EDT (UTC-4) on 2026-03-10
		b.GeneratedAt = time.Date(2026, 3, 10, 18, 30, 0, 0, time.UTC)
		collected := time.Date(2026, 3, 10, 18, 16, 0, 0, time.UTC) // 14:16 EDT
		bedtime := time.Date(2026, 3, 11, 2, 24, 0, 0, time.UTC)    // 22:24 EDT
		b.Freshness.Collected = &collected
		b.Plan.Bedtime = &bedtime
		b.Plan.Need = 480
		got := v2report.FormatBriefText(b)
		if bed := findLine(got, "Bed by "); bed != "Bed by 22:24 for 100% sleep (need 8 h)" {
			t.Fatalf("bedtime = %q", bed)
		}
		if note := findLine(got, "Note: "); !strings.HasSuffix(note, "Synced 14:16.") {
			t.Fatalf("note = %q", note)
		}
	})
}

func findLine(text, prefix string) string {
	for _, line := range strings.Split(strings.TrimSuffix(text, "\n"), "\n") {
		if strings.HasPrefix(line, prefix) {
			return line
		}
	}
	return ""
}

func sampleWeekBrief() v2report.Brief {
	b := sampleBrief("week")
	b.Trend = v2report.BriefTrends{
		Recovery: v2report.BriefTrend{
			Direction:        fixturePointer("below"),
			Days7:            7,
			Days30:           30,
			BriefTrendValues: &v2report.BriefTrendValues{Mean7: fixturePointer(58.5), Mean30: fixturePointer(62.2)},
		},
		HRV: v2report.BriefTrend{
			Direction:        fixturePointer("near"),
			Days7:            7,
			Days30:           30,
			BriefTrendValues: &v2report.BriefTrendValues{Mean7: fixturePointer(51.1), Mean30: fixturePointer(52.1)},
		},
		NonREMHR: v2report.BriefTrend{
			Direction:        fixturePointer("near"),
			Days7:            7,
			Days30:           30,
			BriefTrendValues: &v2report.BriefTrendValues{Mean7: fixturePointer(54.3), Mean30: fixturePointer(54.3)},
		},
		Asleep: v2report.BriefTrend{
			Direction:        fixturePointer("near"),
			Days7:            7,
			Days30:           30,
			BriefTrendValues: &v2report.BriefTrendValues{Mean7: fixturePointer(431.8), Mean30: fixturePointer(432.0)},
		},
		RestingHR: v2report.BriefTrend{
			Direction:        fixturePointer("near"),
			Days7:            7,
			Days30:           30,
			BriefTrendValues: &v2report.BriefTrendValues{Mean7: fixturePointer(56.0), Mean30: fixturePointer(57.0)},
		},
	}
	b.SleepTiming = &v2report.BriefSleepTiming{
		Nights: 7,
		BriefSleepTimingValues: &v2report.BriefSleepTimingValues{
			MeanBedtime:   fixturePointer("23:41"),
			SpreadMinutes: fixturePointer(38),
		},
	}
	b.Week = &v2report.BriefWeek{
		From:     "2026-03-09",
		To:       "2026-03-10",
		Days:     2,
		Complete: false,
		Workouts: v2report.BriefWeekWorkouts{Total: 4, Detected: 1, BySport: []v2report.BriefWeekSport{}},
		Metrics: &v2report.WeekMetrics{
			Zones45: v2report.WeekMetric{Value: fixturePointer(92.0), LastWeek: fixturePointer(60.0), Change: fixturePointer(32.0)},
			Strain:  v2report.WeekMetric{Value: fixturePointer(11.2)},
			Steps:   v2report.WeekMetric{Value: fixturePointer(52300.0), LastWeek: fixturePointer(48100.0)},
		},
	}
	return b
}

func TestBriefTextNoNote(t *testing.T) {
	t.Run("fresh_and_real_drops_note", func(t *testing.T) {
		for _, part := range []string{"morning", "evening", "week"} {
			var b v2report.Brief
			if part == "week" {
				b = sampleWeekBrief()
			} else {
				b = sampleBrief(part)
			}
			b.Synthetic = false
			got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
			if note := findLine(got, "Note: "); note != "" {
				t.Fatalf("%s: expected no Note line, got %q", part, note)
			}
		}
	})

	t.Run("stale_same_day", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Freshness.CollectorStale = true
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Stale, last sync 14:16." {
			t.Fatalf("note = %q", note)
		}
	})

	t.Run("device_stale_different_day", func(t *testing.T) {
		b := sampleBrief("evening")
		yesterday := time.Date(2026, 3, 9, 21, 40, 0, 0, time.UTC)
		b.Freshness.Collected = &yesterday
		b.Freshness.DeviceStale = fixturePointer(true)
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Stale, last sync 2026-03-09 21:40." {
			t.Fatalf("note = %q", note)
		}
	})

	t.Run("unsynced", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Freshness.Collected = nil
		b.Freshness.CollectorStale = true
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Not synced yet." {
			t.Fatalf("note = %q", note)
		}
	})

	t.Run("synthetic_only", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Synthetic = true
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Synthetic data." {
			t.Fatalf("note = %q", note)
		}
	})

	t.Run("synthetic_and_stale", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Synthetic = true
		b.Freshness.CollectorStale = true
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Synthetic data. Stale, last sync 14:16." {
			t.Fatalf("note = %q", note)
		}
	})

	t.Run("synthetic_and_unsynced", func(t *testing.T) {
		b := sampleBrief("morning")
		b.Synthetic = true
		b.Freshness.Collected = nil
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		if note := findLine(got, "Note: "); note != "Note: Synthetic data. Not synced yet." {
			t.Fatalf("note = %q", note)
		}
	})
}

func TestBriefTextWeekFormattingAndOmissions(t *testing.T) {
	t.Run("full_week_example_no_note", func(t *testing.T) {
		b := sampleWeekBrief()
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		want := strings.Join([]string{
			"Sleep 7-day: 7 h 12 min asleep · bed 23:41 avg, spread 38 min · tonight's goal 22:24",
			"Recovery 58.5% (30-day 62.2%, below) · HRV 51.1 ms (30-day 52.1, near) · Non-REM HR 54.3 bpm (30-day 54.3, near)",
			"Training this week: 4 sessions + 1 detected · zone 4–5 92 min (last week 60) · strain avg 11.2",
			"Activity this week: 52,300 steps (last week 48,100) · resting HR 56.0 bpm (30-day 57.0, near)",
			"Tomorrow: hold — recovery high, hard minutes up on last week.",
		}, "\n") + "\n"
		if got != want {
			t.Fatalf("week mismatch:\ngot:\n%s\nwant:\n%s", got, want)
		}
		assertBriefTextShape(t, got, "week", false, 120)
	})

	t.Run("omits_empty_lines_and_keeps_tomorrow", func(t *testing.T) {
		b := sampleWeekBrief()
		b.Trend = v2report.BriefTrends{}
		b.SleepTiming = &v2report.BriefSleepTiming{Nights: 0, BriefSleepTimingValues: &v2report.BriefSleepTimingValues{}}
		b.Plan = nil
		b.Week = &v2report.BriefWeek{Workouts: v2report.BriefWeekWorkouts{BySport: []v2report.BriefWeekSport{}}, Metrics: &v2report.WeekMetrics{}}
		b.Recovery.Band = nil
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		want := "Tomorrow: hold — not enough data yet.\n"
		if got != want {
			t.Fatalf("empty week:\ngot:\n%s\nwant:\n%s", got, want)
		}
	})

	t.Run("partial_missing_values_and_null_recovery_direction", func(t *testing.T) {
		b := sampleWeekBrief()
		b.Plan = nil
		b.SleepTiming = &v2report.BriefSleepTiming{Nights: 2, BriefSleepTimingValues: &v2report.BriefSleepTimingValues{}}
		b.Trend.Recovery.Direction = nil
		b.Trend.HRV = v2report.BriefTrend{BriefTrendValues: &v2report.BriefTrendValues{}}
		b.Week.Workouts = v2report.BriefWeekWorkouts{Total: 1, Detected: 0}
		b.Week.Metrics.Zones45 = v2report.WeekMetric{Value: fixturePointer(30.0)}
		b.Week.Metrics.Strain = v2report.WeekMetric{}
		b.Week.Metrics.Steps = v2report.WeekMetric{}
		got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
		want := strings.Join([]string{
			"Sleep 7-day: 7 h 12 min asleep · bed —, spread —",
			"Recovery 58.5% (30-day 62.2%) · HRV — · Non-REM HR 54.3 bpm (30-day 54.3, near)",
			"Training this week: 1 session + 0 detected · zone 4–5 30 min (last week —) · strain avg —",
			"Activity this week: steps — · resting HR 56.0 bpm (30-day 57.0, near)",
			"Tomorrow: hold — recovery high, hard minutes level on last week.",
		}, "\n") + "\n"
		if got != want {
			t.Fatalf("partial week:\ngot:\n%s\nwant:\n%s", got, want)
		}
	})
}

func TestBriefTextWeekTomorrowRules(t *testing.T) {
	cases := []struct {
		name   string
		mutate func(*v2report.Brief)
		want   string
	}{
		{
			name: "collector_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.CollectorStale = true
				b.Adverse = []string{"respiratory_rate"}
			},
			want: "Tomorrow: sync first — data may be old.",
		},
		{
			name: "device_stale",
			mutate: func(b *v2report.Brief) {
				b.Freshness.DeviceStale = fixturePointer(true)
			},
			want: "Tomorrow: sync first — data may be old.",
		},
		{
			name: "vitals_adverse",
			mutate: func(b *v2report.Brief) {
				b.Adverse = []string{"resting_hr"}
				b.Trend.Recovery.Direction = fixturePointer("below")
				b.Trend.HRV.Direction = fixturePointer("below")
			},
			want: "Tomorrow: ease — overnight vitals outside your usual range.",
		},
		{
			name: "recovery_and_hrv_trending_down",
			mutate: func(b *v2report.Brief) {
				b.Trend.Recovery.Direction = fixturePointer("below")
				b.Trend.HRV.Direction = fixturePointer("below")
				b.Target.Intent = "overreach"
			},
			want: "Tomorrow: ease — recovery and HRV trending down.",
		},
		{
			name: "only_recovery_down_falls_through_to_intent",
			mutate: func(b *v2report.Brief) {
				b.Trend.Recovery.Direction = fixturePointer("below")
				b.Trend.HRV.Direction = fixturePointer("near")
				b.Target.Intent = "restore"
				b.Recovery.Band = fixturePointer("low")
				b.Week.Metrics.Zones45.Change = fixturePointer(-15.0)
			},
			want: "Tomorrow: ease — recovery low, hard minutes down on last week.",
		},
		{
			name: "intent_maintain_up",
			mutate: func(b *v2report.Brief) {
				b.Target.Intent = "maintain"
				b.Recovery.Band = fixturePointer("medium")
				b.Week.Metrics.Zones45.Change = fixturePointer(20.0)
			},
			want: "Tomorrow: hold — recovery medium, hard minutes up on last week.",
		},
		{
			name: "intent_overreach_level_zero",
			mutate: func(b *v2report.Brief) {
				b.Target.Intent = "overreach"
				b.Recovery.Band = fixturePointer("high")
				b.Week.Metrics.Zones45.Change = fixturePointer(0.0)
			},
			want: "Tomorrow: push — recovery high, hard minutes level on last week.",
		},
		{
			name: "intent_overreach_level_nil",
			mutate: func(b *v2report.Brief) {
				b.Target.Intent = "overreach"
				b.Recovery.Band = fixturePointer("high")
				b.Week.Metrics.Zones45.Change = nil
			},
			want: "Tomorrow: push — recovery high, hard minutes level on last week.",
		},
		{
			name: "no_intent",
			mutate: func(b *v2report.Brief) {
				b.Target.Intent = ""
			},
			want: "Tomorrow: hold — not enough data yet.",
		},
		{
			name: "no_recovery_band",
			mutate: func(b *v2report.Brief) {
				b.Target.Intent = "maintain"
				b.Recovery.Band = nil
			},
			want: "Tomorrow: hold — not enough data yet.",
		},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			b := sampleWeekBrief()
			tc.mutate(&b)
			got := v2report.FormatBriefTextWithOptions(b, v2report.BriefTextOptions{NoNote: true})
			line := findLine(got, "Tomorrow: ")
			if line != tc.want {
				t.Fatalf("tomorrow = %q, want %q\nfull:\n%s", line, tc.want, got)
			}
			_, reason, ok := strings.Cut(line, " — ")
			if !ok {
				t.Fatalf("missing em-dash separator: %q", line)
			}
			if words := len(strings.Fields(reason)); words > 8 {
				t.Fatalf("reason exceeds 8 words (%d): %q", words, reason)
			}
		})
	}
}
