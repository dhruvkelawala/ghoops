package score_test

import (
	"encoding/json"
	"fmt"
	"os"
	"reflect"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

const vo2Date = "2026-03-10"

type vo2Observation struct {
	Offset int
	Value  float64
}

func TestVO2MaxVectors(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/scores/vo2_max.json")
	if err != nil {
		t.Fatal(err)
	}
	var vectors struct {
		Cases []struct {
			Name     string
			Resting  []vo2Observation
			Fitbit   []vo2Observation
			Max      *int
			Sex      *string
			Age      *int
			Expected json.RawMessage
		}
		Norms map[string]map[int][3]float64
	}
	if err := json.Unmarshal(raw, &vectors); err != nil {
		t.Fatal(err)
	}
	for _, tc := range vectors.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			state := vo2State(tc.Age)
			for _, obs := range tc.Resting {
				state.Records = append(state.Records, vo2Record(obs, "daily-resting-heart-rate", "dailyRestingHeartRate", "beatsPerMinute"))
			}
			for _, obs := range tc.Fitbit {
				state.Records = append(state.Records, vo2Record(obs, "daily-vo2-max", "dailyVo2Max", "vo2Max"))
			}
			cfg := config.Defaults()
			cfg.Sex, cfg.MaxHR = tc.Sex, tc.Max
			e := engine(t, state, vo2Date+"T14:30:00Z", cfg)
			testutil.CompareJSON(t, e.VO2(vo2Date, e.Strain(vo2Date)), tc.Expected, true)
		})
	}
	t.Run("FRIEND 2022 treadmill percentiles", func(t *testing.T) {
		want := make(map[string]map[int]score.VO2LevelEdges)
		for sex, decades := range vectors.Norms {
			want[sex] = make(map[int]score.VO2LevelEdges)
			for age, edges := range decades {
				want[sex][age] = score.VO2LevelEdges{P20: edges[0], P50: edges[1], P80: edges[2]}
			}
		}
		if !reflect.DeepEqual(score.VO2Norms, want) {
			t.Fatalf("FRIEND percentiles differ from research §2: %v", score.VO2Norms)
		}
	})
	for sex, decades := range vectors.Norms {
		for age, edges := range decades {
			levels := []string{"low", "below_average", "above_average", "high"}
			for i, edge := range edges {
				for _, tc := range []struct {
					value float64
					level string
				}{
					{edge - 0.1, levels[i]},
					{edge, levels[i+1]},
					{edge - 0.01, levels[i+1]},
				} {
					t.Run(fmt.Sprintf("%s/%d/%g", sex, age, tc.value), func(t *testing.T) {
						state := vo2State(&age)
						state.Records = []health.Record{vo2Record(vo2Observation{Value: tc.value}, "daily-vo2-max", "dailyVo2Max", "vo2Max")}
						cfg := config.Defaults()
						cfg.Sex = &sex
						e := engine(t, state, vo2Date+"T14:30:00Z", cfg)
						got := e.VO2(vo2Date, e.Strain(vo2Date))
						if got.Level == nil || *got.Level != tc.level {
							t.Fatalf("rounded value %v should classify as %s, got %+v", tc.value, tc.level, got)
						}
					})
				}
			}
		}
	}
}

func vo2State(age *int) store2.State2 {
	state := store2.State2{Synthetic: true}
	if age != nil {
		state.User = map[string]store2.UserResource{"profile": {Status: "ok", Body: json.RawMessage(fmt.Sprintf(`{"age":%d}`, *age))}}
	}
	return state
}

func vo2Record(obs vo2Observation, stream, point, field string) health.Record {
	day, _ := time.Parse(time.DateOnly, vo2Date)
	day = day.AddDate(0, 0, obs.Offset)
	return health.Record{
		Type: stream, Stream: "raw", Date: day.Format(time.DateOnly), Synthetic: true,
		Raw: json.RawMessage(fmt.Sprintf(`{"%s":{"date":{"year":%d,"month":%d,"day":%d},"%s":%g}}`, point, day.Year(), day.Month(), day.Day(), field, obs.Value)),
	}
}
