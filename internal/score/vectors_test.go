package score_test

import (
	"encoding/json"
	"math"
	"os"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/score"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func vectorFile(t *testing.T, name string, target any) {
	t.Helper()
	b, err := os.ReadFile("../../fixtures/v2/scores/" + name + ".json")
	if err != nil {
		t.Fatal(err)
	}
	if err = json.Unmarshal(b, target); err != nil {
		t.Fatal(err)
	}
}
func TestRecoveryGoldenVectors(t *testing.T) {
	var file struct {
		Cases []struct {
			Name     string
			Input    score.RecoveryInput
			Expected json.RawMessage
		}
	}
	vectorFile(t, "recovery", &file)
	for _, tc := range file.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			got := score.ComputeRecovery(tc.Input)
			b, _ := json.Marshal(got)
			var body map[string]any
			_ = json.Unmarshal(b, &body)
			if got.Components != nil {
				c := body["components"].(map[string]any)
				c["hrv_ln"] = math.Round(math.Log(*got.Inputs.HRV)*1e4) / 1e4
				c["hrv_baseline_ln_mean"] = got.Baseline.HRV.Mean
				c["hrv_baseline_ln_sd"] = got.Baseline.HRV.SD
				c["non_rem_hr_baseline_mean"] = got.Baseline.NonREMHR.Mean
				c["non_rem_hr_baseline_sd"] = got.Baseline.NonREMHR.SD
			}
			testutil.CompareJSON(t, body, tc.Expected, true)
		})
	}
}
func TestRecoveryReportsTheWeightsItUsed(t *testing.T) {
	var file struct {
		Cases []struct {
			Name     string
			Input    score.RecoveryInput
			Expected struct{ Components *score.Components }
		}
	}
	vectorFile(t, "recovery", &file)
	for _, tc := range file.Cases {
		if tc.Expected.Components == nil {
			continue
		}
		t.Run(tc.Name, func(t *testing.T) {
			c := score.ComputeRecovery(tc.Input).Components
			if c == nil {
				t.Fatal("missing components")
			}
			w := c.Weights
			if math.Abs(w.HRV+w.NonREMHR+w.Sleep-1) > 1e-9 {
				t.Fatalf("reported weights do not sum to 1: %+v", w)
			}
			base := w.HRV*c.HRVScore + w.NonREMHR*c.NonREMHRScore + w.Sleep*c.Sleep
			if math.Abs(base-c.Base) > 0.1 {
				t.Fatalf("reported weights give %v, weighted_base is %v", base, c.Base)
			}
		})
	}
}
func TestStrainGoldenVectors(t *testing.T) {
	var file struct {
		Cases []struct {
			Name     string
			Input    score.MinuteInput
			Expected json.RawMessage
		}
		Scale      []struct{ Trimp, Strain float64 } `json:"trimp_to_strain"`
		References []struct {
			Name  string
			Input struct {
				Rest      float64 `json:"resting_hr"`
				Max       float64 `json:"max_hr"`
				Profile   string  `json:"trimp_profile"`
				HeartRate []struct {
					Minutes int
					Average float64 `json:"avg_bpm"`
				} `json:"heart_rate_profile"`
			}
			Expected struct{ Trimp, Strain float64 }
		} `json:"reference_sessions"`
	}
	vectorFile(t, "strain", &file)
	for _, tc := range file.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			testutil.CompareJSON(t, score.ComputeMinutes(tc.Input, "banister_b192"), tc.Expected, true)
		})
	}
	if len(file.References) == 0 {
		t.Fatal("missing current-scale reference sessions")
	}
	for _, tc := range file.References {
		t.Run(tc.Name, func(t *testing.T) {
			in := score.MinuteInput{Rest: tc.Input.Rest, Max: tc.Input.Max}
			for _, part := range tc.Input.HeartRate {
				in.Averages = append(in.Averages, steadyMinutes(part.Minutes, part.Average)...)
			}
			in.Expected = len(in.Averages)
			got := score.ComputeMinutes(in, tc.Input.Profile)
			if got.Strain == nil {
				t.Fatal("reference session has no strain")
			}
			if *got.Strain != tc.Expected.Strain || got.Trimp != tc.Expected.Trimp {
				t.Fatalf("current scale changed: TRIMP %g, Strain %g; want %+v", got.Trimp, *got.Strain, tc.Expected)
			}
		})
	}
	for _, tc := range file.Scale {
		if got := score.TrimpToStrain(tc.Trimp); math.Abs(got-tc.Strain) > .1+1e-9 {
			t.Fatalf("TRIMP %v: got %v want %v", tc.Trimp, got, tc.Strain)
		}
	}
}
func TestStrainAtReserveBoundaries(t *testing.T) {
	for _, tc := range []struct {
		name      string
		bpm       float64
		trimp     float64
		below, z1 int
	}{
		{name: "below resting heart rate", bpm: 49, below: 100},
		{name: "at resting heart rate", bpm: 50, below: 100},
		{name: "just below zone one", bpm: 79.99, trimp: 5.1, below: 100},
		{name: "at zone one", bpm: 80, trimp: 34.2, z1: 100},
	} {
		t.Run(tc.name, func(t *testing.T) {
			in := score.MinuteInput{Rest: 50, Max: 150, Averages: steadyMinutes(100, tc.bpm), Expected: 100}
			got := score.ComputeMinutes(in, "banister_b192")
			if got.Trimp != tc.trimp || got.Zones.Below != tc.below || got.Zones.Z1 != tc.z1 {
				t.Fatalf("got TRIMP %g, below-zone minutes %d, Zone 1 minutes %d; want %g, %d, %d",
					got.Trimp, got.Zones.Below, got.Zones.Z1, tc.trimp, tc.below, tc.z1)
			}
		})
	}
}

func TestSleepGoldenVectors(t *testing.T) {
	var file struct {
		Need []struct {
			Name     string
			Input    score.SleepNeedInput
			Expected json.RawMessage
		} `json:"sleep_need"`
		Consistency []struct {
			Name  string
			Input struct {
				Date   string         `json:"date"`
				Sleeps []health.Sleep `json:"sleeps"`
			}
			Expected json.RawMessage
		}
	}
	vectorFile(t, "sleep", &file)
	for _, tc := range file.Need {
		t.Run(tc.Name, func(t *testing.T) {
			n, r := score.ComputeSleepNeed(tc.Input)
			b, _ := json.Marshal(n)
			var body map[string]any
			_ = json.Unmarshal(b, &body)
			body["performance"], body["band"] = r.Value, r.Band
			testutil.CompareJSON(t, body, tc.Expected, true)
		})
	}
	for _, tc := range file.Consistency {
		t.Run(tc.Name, func(t *testing.T) {
			state := consistencyFixture(t, tc.Input.Sleeps)
			e := engine(t, state, tc.Input.Date+"T14:00:00Z", config.Defaults())
			testutil.CompareJSON(t, e.Sleep(tc.Input.Date).Consistency, tc.Expected, false)
		})
	}
}

func TestConsistencyRecoversWhenShiftedNightLeavesWindow(t *testing.T) {
	var sleeps []health.Sleep
	for day := 1; day <= 8; day++ {
		wake := time.Date(2026, time.March, day, 7, 0, 0, 0, time.UTC)
		if day == 4 {
			wake = wake.Add(-210 * time.Minute)
		}
		night := health.Sleep{Type: "CLASSIC", Interval: health.Interval{Start: wake.Add(-8 * time.Hour), End: wake}}
		night.Metadata.Main = true
		sleeps = append(sleeps, night)
	}
	e := engine(t, consistencyFixture(t, sleeps), "2026-03-08T14:00:00Z", config.Defaults())
	for _, date := range []string{"2026-03-05", "2026-03-07"} {
		value := e.Sleep(date).Consistency.Value
		if value == nil || *value >= 100 {
			t.Fatalf("shifted night should reduce consistency while inside the window")
		}
	}
	value := e.Sleep("2026-03-08").Consistency.Value
	if value == nil || *value != 100 {
		t.Fatal("consistency should return to 100 once the shifted night leaves the window")
	}
}

func consistencyFixture(t *testing.T, sleeps []health.Sleep) store2.State2 {
	t.Helper()
	state := store2.Empty()
	loc, err := time.LoadLocation("Europe/London")
	if err != nil {
		t.Fatal(err)
	}
	for _, sleep := range sleeps {
		body, err := json.Marshal(map[string]health.Sleep{"sleep": sleep})
		if err != nil {
			t.Fatal(err)
		}
		date := sleep.Interval.End.In(loc).Format("2006-01-02")
		state.Records = append(state.Records, testutil.Record(t, "sleep", "reconciled", date, string(body)))
	}
	return state
}

func TestSleepDebtNeverExceedsShortfallsOnly(t *testing.T) {
	const base = 450
	nights := []*int{nil}
	for _, asleep := range []int{1, 300, 449, 450, 451, 600, 750} {
		nights = append(nights, &asleep)
	}
	for _, recent := range nights {
		for _, middle := range nights {
			for _, oldest := range nights {
				prior := []*int{recent, middle, oldest}
				shortfalls := 0
				for _, asleep := range prior {
					if asleep != nil {
						shortfalls += max(0, base-*asleep)
					}
				}
				oldExtra := min(60, int(math.Round(float64(shortfalls)/4)))
				need, _ := score.ComputeSleepNeed(score.SleepNeedInput{Base: base, Prior: prior})
				if need.DebtExtra > oldExtra {
					t.Fatalf("debt extra %d exceeds the shortfalls-only result %d", need.DebtExtra, oldExtra)
				}
			}
		}
	}
}
