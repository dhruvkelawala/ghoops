package v2report_test

import (
	"encoding/json"
	"fmt"
	"math"
	"os"
	"reflect"
	"testing"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func TestComparisonSteadyVectors(t *testing.T) {
	var vectors struct {
		Cases []struct {
			Name, Metric string
			Values       []float64
			Expected     json.RawMessage
		}
	}
	data, err := os.ReadFile("../../fixtures/v2/scores/steady.json")
	if err != nil {
		t.Fatal(err)
	}
	if err := json.Unmarshal(data, &vectors); err != nil {
		t.Fatal(err)
	}
	records := map[string]struct{ stream, object, field string }{
		"respiratory_rate_bpm": {"daily-respiratory-rate", "dailyRespiratoryRate", "breathsPerMinute"},
		"hrv_rmssd_ms":         {"daily-heart-rate-variability", "dailyHeartRateVariability", "averageHeartRateVariabilityMilliseconds"},
		"resting_hr_bpm":       {"daily-resting-heart-rate", "dailyRestingHeartRate", "beatsPerMinute"},
	}
	for _, tc := range vectors.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			spec := records[tc.Metric]
			state := store2.Empty()
			for i, value := range tc.Values {
				day := 1 + i
				date := fmt.Sprintf("2026-03-%02d", day)
				payload := fmt.Sprintf(`{%q:{"date":{"year":2026,"month":3,"day":%d},%q:%g}}`, spec.object, day, spec.field, value)
				state.Records = append(state.Records, testutil.Record(t, spec.stream, "raw", date, payload))
			}
			b, err := v2report.New(state, fixtureTime("2026-03-10T14:30:00Z"), config.Defaults(), v2report.Options{})
			if err != nil {
				t.Fatal(err)
			}
			metrics := b.Day("2026-03-10").Comparison.Metrics
			actual := map[string]v2report.ComparisonValue{
				"respiratory_rate_bpm": metrics.RR,
				"hrv_rmssd_ms":         metrics.HRV,
				"resting_hr_bpm":       metrics.RHR,
			}
			got, err := json.Marshal(actual[tc.Metric])
			if err != nil {
				t.Fatal(err)
			}
			var observed, expected map[string]any
			if err := json.Unmarshal(got, &observed); err != nil {
				t.Fatal(err)
			}
			if err := json.Unmarshal(tc.Expected, &expected); err != nil {
				t.Fatal(err)
			}
			if !reflect.DeepEqual(observed, expected) {
				t.Fatalf("comparison = %s, want %s", got, tc.Expected)
			}
		})
	}
}

func TestHRVMeansMatchThePriorThirtyDays(t *testing.T) {
	b := sleepBuilder(t, "full", "")
	days := b.Days("2026-02-08", "2026-03-09")
	if len(days.Days) != 30 {
		t.Fatalf("got %d rows, want 30", len(days.Days))
	}
	product, count := 1.0, 0
	for _, row := range days.Days {
		if row.HRV != nil {
			product *= *row.HRV
			count++
		}
	}
	want := math.Round(10*math.Pow(product, 1/float64(count))) / 10
	day := b.Day("2026-03-10")
	for _, got := range []*float64{day.Comparison.Metrics.HRV.Mean, days.Summary["hrv_rmssd_ms"].Mean} {
		if got == nil || *got != want {
			t.Fatalf("HRV mean should be %g in both bodies", want)
		}
	}
}
