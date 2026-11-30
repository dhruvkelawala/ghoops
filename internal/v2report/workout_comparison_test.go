package v2report_test

import (
	"encoding/json"
	"fmt"
	"net/url"
	"reflect"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

type comparisonSession struct {
	id, sport, start string
	bpm              float64
}

func TestWorkoutComparison(t *testing.T) {
	const date = "2026-03-10"
	sportTarget := comparisonSession{"target", "BOXING", "2026-03-10T12:00:00Z", 130}
	first := comparisonSession{"first", "BOXING", "2025-12-10T12:00:00Z", 100}
	second := comparisonSession{"second", "BOXING", "2026-03-06T12:00:00Z", 110}
	third := comparisonSession{"third", "BOXING", "2026-03-07T12:00:00Z", 120}
	otherSport := comparisonSession{"other", "KICKBOXING", "2026-03-08T12:00:00Z", 160}
	sameSportWant := `{"basis":"sport","sport":"BOXING","window_days":90,"count":3,"strain_mean":3.4,"strain_steady":0.4,"avg_hr_mean":110,"avg_hr_steady":5}`
	check := func(t *testing.T, b *v2report.Builder, id, want string) {
		t.Helper()
		raw, err := json.Marshal(comparisonWorkout(t, b.Day(date).Workouts, id))
		if err != nil {
			t.Fatal(err)
		}
		var fields map[string]any
		if err := json.Unmarshal(raw, &fields); err != nil {
			t.Fatal(err)
		}
		var expected any
		if err := json.Unmarshal([]byte(want), &expected); err != nil {
			t.Fatal(err)
		}
		if actual, present := fields["comparison"]; !present || !reflect.DeepEqual(actual, expected) {
			t.Fatalf("comparison = %v (present: %t), want %s", actual, present, want)
		}
	}

	t.Run("same_sport_only", func(t *testing.T) {
		cutoff := comparisonSession{"too-old", "BOXING", "2025-12-10T11:45:00Z", 170}
		later := comparisonSession{"later", "BOXING", "2026-03-10T13:00:00Z", 170}
		uploaded := third
		uploaded.id = ""
		start := fixtureTime(uploaded.start)
		opts := v2report.Options{Activities: []activities.Record{{Upload: activities.Upload{
			ID: "7c0b0000-0000-4000-8000-000000000001", ExerciseType: "BOXING", DisplayName: "Boxing",
			Start: start, End: start.Add(15 * time.Minute), Origin: "added",
		}}}}
		b := workoutComparisonBuilder(t, []comparisonSession{sportTarget, first, second, uploaded, otherSport, cutoff, later}, nil, opts)
		check(t, b, sportTarget.id, sameSportWant)
	})
	t.Run("uses_effective_sport_after_alias", func(t *testing.T) {
		aliased := third
		aliased.sport = "KICKBOXING"
		b := workoutComparisonBuilder(t, []comparisonSession{sportTarget, first, second, aliased}, map[string]string{"KICKBOXING": "BOXING"}, v2report.Options{})
		check(t, b, sportTarget.id, sameSportWant)
	})
	t.Run("hidden_peer_is_ignored", func(t *testing.T) {
		hidden := comparisonSession{"hidden", "BOXING", "2026-03-08T12:00:00Z", 170}
		edited := second
		edited.sport = "KICKBOXING"
		opts := v2report.Options{Edits: []activities.Edit{{ID: hidden.id, Hidden: true}, {ID: edited.id, ExerciseType: fixturePointer("BOXING")}}}
		b := workoutComparisonBuilder(t, []comparisonSession{sportTarget, first, edited, third, hidden}, nil, opts)
		check(t, b, sportTarget.id, sameSportWant)
	})
	t.Run("detected_efforts_use_detected_peers", func(t *testing.T) {
		b := workoutComparisonBuilder(t, []comparisonSession{
			{"", "", "2026-03-05T12:00:00Z", 140},
			{"", "", "2026-03-06T12:00:00Z", 150},
			{"", "", "2026-03-07T12:00:00Z", 160},
			{"", "", sportTarget.start, 170},
			otherSport,
		}, nil, v2report.Options{})
		check(t, b, "effort-"+sportTarget.start, `{"basis":"detected","sport":null,"window_days":90,"count":3,"strain_mean":7,"strain_steady":0.5,"avg_hr_mean":150,"avg_hr_steady":5}`)
	})
	t.Run("two_scored_peers_give_null", func(t *testing.T) {
		unscored := third
		unscored.bpm = 0
		b := workoutComparisonBuilder(t, []comparisonSession{sportTarget, first, second, unscored}, nil, v2report.Options{})
		check(t, b, sportTarget.id, "null")
	})
	t.Run("same_result_across_workouts_ranges", func(t *testing.T) {
		b := workoutComparisonBuilder(t, []comparisonSession{sportTarget, first, second, third}, nil, v2report.Options{})
		read := func(from string) score.Workout {
			body, err := b.Build("workouts", url.Values{"from": {from}, "to": {date}})
			if err != nil {
				t.Fatal(err)
			}
			return comparisonWorkout(t, body.(v2report.Workouts).Workouts, sportTarget.id)
		}
		singleDay, multipleDays := read(date), read("2026-03-05")
		if !reflect.DeepEqual(singleDay, multipleDays) {
			t.Fatal("the workout comparison changed with the requested range")
		}
		singleDay.HR = nil
		day := comparisonWorkout(t, b.Day(date).Workouts, sportTarget.id)
		if !reflect.DeepEqual(singleDay, day) {
			t.Fatal("workouts and day returned different workout details")
		}
		check(t, b, sportTarget.id, sameSportWant)
	})
}

func comparisonWorkout(t *testing.T, workouts []score.Workout, id string) score.Workout {
	t.Helper()
	for _, workout := range workouts {
		if workout.ID == id {
			return workout
		}
	}
	t.Fatalf("no workout with id %q", id)
	return score.Workout{}
}

func workoutComparisonBuilder(t *testing.T, sessions []comparisonSession, aliases map[string]string, opts v2report.Options) *v2report.Builder {
	t.Helper()
	state := store2.Empty()
	for _, s := range sessions {
		start := fixtureTime(s.start)
		date := start.Format(time.DateOnly)
		end := start.Add(15 * time.Minute)
		if s.id != "" {
			data := fmt.Sprintf(`{"name":"users/synthetic/dataTypes/exercise/dataPoints/%s","exercise":{"exerciseType":%q,"interval":{"startTime":%q,"endTime":%q}}}`, s.id, s.sport, s.start, end.Format(time.RFC3339))
			state.Records = append(state.Records, testutil.Record(t, "exercise", "raw", date, data))
		}
		resting := fmt.Sprintf(`{"dailyRestingHeartRate":{"date":{"year":%d,"month":%d,"day":%d},"beatsPerMinute":55}}`, start.Year(), start.Month(), start.Day())
		state.Records = append(state.Records, testutil.Record(t, "daily-resting-heart-rate", "raw", date, resting))
		if s.bpm == 0 {
			continue
		}
		minutes := store2.MinuteDay{Date: date}
		for at := start; at.Before(end); at = at.Add(time.Minute) {
			minutes.Windows = append(minutes.Windows, store2.Minute{Start: at.Unix(), Min: s.bpm, Avg: s.bpm, Max: s.bpm})
		}
		state.HRMinutes = append(state.HRMinutes, minutes)
	}
	cfg := config.Defaults()
	cfg.MaxHR = fixturePointer(180)
	for from, to := range aliases {
		cfg.SportAliases[from] = to
	}
	b, err := v2report.New(state, fixtureTime("2026-03-10T14:30:00Z"), cfg, opts)
	if err != nil {
		t.Fatal(err)
	}
	return b
}
