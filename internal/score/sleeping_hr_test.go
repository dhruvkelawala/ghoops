package score_test

import (
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func TestSleepingHRVectors(t *testing.T) {
	var vectors struct {
		Cases []struct {
			Name     string
			Previous bool
			Resting  *int
			Runs     [][3]float64
			Expected json.RawMessage
		}
	}
	raw, err := os.ReadFile("../../fixtures/v2/scores/sleeping_hr.json")
	if err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(raw, &vectors); err != nil {
		t.Fatal(err)
	}
	start := time.Date(2026, 3, 10, 0, 0, 0, 0, time.UTC)
	for _, tc := range vectors.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			state := store2.Empty()
			state.Records = append(state.Records, sleepingHRNight(start))
			if tc.Previous {
				state.Records = append(state.Records, sleepingHRNight(start.AddDate(0, 0, -1)))
			}
			if tc.Resting != nil {
				state.Records = append(state.Records, health.Record{Type: "daily-resting-heart-rate", Date: "2026-03-10", Raw: json.RawMessage(fmt.Sprintf(`{"dailyRestingHeartRate":{"date":{"year":2026,"month":3,"day":10},"beatsPerMinute":%d}}`, *tc.Resting))})
			}
			minutes := map[string][]store2.Minute{}
			for _, run := range tc.Runs {
				offset, count, bpm := int(run[0]), int(run[1]), run[2]
				for i := 0; i < count; i++ {
					at := start.Add(time.Duration(offset+i) * time.Minute)
					date := at.Format("2006-01-02")
					minutes[date] = append(minutes[date], store2.Minute{Start: at.Unix(), Min: bpm, Avg: bpm, Max: bpm})
				}
			}
			for date, windows := range minutes {
				state.HRMinutes = append(state.HRMinutes, store2.MinuteDay{Date: date, Windows: windows})
			}
			e := engine(t, state, "2026-03-10T14:30:00Z", config.Defaults())
			result := e.SleepDetail("2026-03-10")
			testutil.CompareJSON(t, result.SleepingHR, tc.Expected, false)
		})
	}
}

func sleepingHRNight(start time.Time) health.Record {
	label := func(offset time.Duration) string { return start.Add(offset).Format(time.RFC3339) }
	raw := fmt.Sprintf(`{"sleep":{"interval":{"startTime":%q,"endTime":%q},"type":"STAGES","stages":[{"startTime":%q,"endTime":%q,"type":"AWAKE"}],"summary":{"minutesAsleep":230},"metadata":{"mainSleep":true,"processed":true}}}`, label(0), label(4*time.Hour), label(time.Hour), label(70*time.Minute))
	return health.Record{Type: "sleep", Stream: "reconciled", Date: start.Format("2006-01-02"), Raw: json.RawMessage(raw)}
}

func TestSleepingHRVDetailKeepsIndependentFields(t *testing.T) {
	const date, stream = "2026-03-10", "daily-heart-rate-variability"
	state := fixtureState(t, "full")
	for _, record := range state.Records {
		if record.Type == stream && record.Date == date {
			record.Raw = json.RawMessage(strings.ReplaceAll(string(record.Raw), "62.7", "62.6"))
			state.Records = append(state.Records, record)
			break
		}
	}
	e := engine(t, state, "2026-03-10T14:30:00Z", config.Defaults())
	testutil.CompareJSON(t, e.Sleep(date).HRVDetail, []byte(`{"average_ms":56,"deep_sleep_ms":null,"entropy":2.9}`), false)
}
