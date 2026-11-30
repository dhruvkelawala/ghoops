package score_test

import (
	"encoding/json"
	"fmt"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func TestStrainLoadVectors(t *testing.T) {
	var vectors struct {
		Cases []struct {
			Name      string
			NowDay    int `json:"now_day"`
			TargetDay int `json:"target_day"`
			Runs      []struct {
				StartDay int `json:"start_day"`
				Days     int
				Covered  int `json:"covered_minutes"`
				Active   int `json:"active_minutes"`
			}
			Expected json.RawMessage
		}
	}
	vectorFile(t, "strain_load", &vectors)
	const restingHR, activeHR, maxHR = 60, 110, 160
	start := time.Date(2026, time.January, 1, 7, 0, 0, 0, time.UTC)
	for _, tc := range vectors.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			state := store2.Empty()
			for _, run := range tc.Runs {
				for offset := range run.Days {
					wake := start.AddDate(0, 0, run.StartDay+offset)
					date := wake.Format(time.DateOnly)
					state.Records = append(state.Records, health.Record{
						Type: "daily-resting-heart-rate", Date: date,
						Raw: json.RawMessage(fmt.Sprintf(`{"dailyRestingHeartRate":{"date":{"year":%d,"month":%d,"day":%d},"beatsPerMinute":%d}}`, wake.Year(), wake.Month(), wake.Day(), restingHR)),
					})
					day := store2.MinuteDay{Date: date}
					for minute := range run.Covered {
						bpm := float64(restingHR)
						if minute < run.Active {
							bpm = activeHR
						}
						day.Windows = append(day.Windows, store2.Minute{Start: wake.Add(time.Duration(minute) * time.Minute).Unix(), Min: bpm, Avg: bpm, Max: bpm})
					}
					state.HRMinutes = append(state.HRMinutes, day)
				}
			}
			cfg := config.Defaults()
			maximum := maxHR
			cfg.MaxHR = &maximum
			now := start.AddDate(0, 0, tc.NowDay).Add(13 * time.Hour)
			e, err := score.New(state, now, cfg)
			if err != nil {
				t.Fatal(err)
			}
			testutil.CompareJSON(t, e.Load(start.AddDate(0, 0, tc.TargetDay).Format(time.DateOnly)), tc.Expected, false)
		})
	}
}
