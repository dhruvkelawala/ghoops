package v2report

import (
	"encoding/json"
	"os"
	"reflect"
	"testing"
	"time"
)

func TestBriefTrendVectors(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/scores/trend.json")
	if err != nil {
		t.Fatal(err)
	}
	var vectors struct {
		Cases []struct {
			Name      string     `json:"case"`
			Values    []*float64 `json:"values"`
			LastOpen  bool       `json:"last_open"`
			Direction *string    `json:"direction"`
			Days7     int        `json:"days_7"`
			Days30    int        `json:"days_30"`
			Mean7     *float64   `json:"mean_7"`
			Mean30    *float64   `json:"mean_30"`
		} `json:"cases"`
	}
	if err := json.Unmarshal(raw, &vectors); err != nil {
		t.Fatal(err)
	}
	for _, vector := range vectors.Cases {
		t.Run(vector.Name, func(t *testing.T) {
			rows := make([]DayRow, len(vector.Values))
			for i, value := range vector.Values {
				rows[i] = DayRow{CycleStatus: "closed", Recovery: value, HRV: value, NonREMHR: intValue(value), Performance: value, Strain: value, RHR: value}
				if value != nil {
					rows[i].Asleep = ptr(int(*value))
				}
			}
			if vector.LastOpen {
				rows[len(rows)-1].CycleStatus = "open"
			}
			got := briefTrends(rows, true)
			metrics := []BriefTrend{got.Recovery, got.HRV, got.NonREMHR, got.Sleep, got.Asleep, got.Strain, got.RestingHR}
			if vector.LastOpen {
				metrics = []BriefTrend{got.Strain}
			}
			want := BriefTrend{vector.Direction, vector.Days7, vector.Days30, &BriefTrendValues{vector.Mean7, vector.Mean30}}
			for i, metric := range metrics {
				if !reflect.DeepEqual(metric, want) {
					t.Fatalf("metric %d: %+v, values %+v; want %+v, values %+v", i, metric, metric.BriefTrendValues, want, want.BriefTrendValues)
				}
			}
		})
	}
}

func TestBriefRestingHRTrendAboveAndStatusOnly(t *testing.T) {
	rows := make([]DayRow, 30)
	for i := range rows {
		rhr := 55.0
		if i >= 23 {
			rhr = 61.0
		}
		rows[i] = DayRow{CycleStatus: "closed", RHR: &rhr}
	}
	gotValues := briefTrends(rows, true).RestingHR
	if gotValues.Direction == nil || *gotValues.Direction != "above" {
		t.Fatalf("direction = %v, want above", gotValues.Direction)
	}
	if gotValues.Days7 != 7 || gotValues.Days30 != 30 {
		t.Fatalf("days = (%d, %d), want (7, 30)", gotValues.Days7, gotValues.Days30)
	}
	if gotValues.Mean7 == nil || *gotValues.Mean7 != 61.0 || gotValues.Mean30 == nil || *gotValues.Mean30 != 56.4 {
		t.Fatalf("means = (%v, %v), want (61.0, 56.4)", gotValues.Mean7, gotValues.Mean30)
	}

	gotStatus := briefTrends(rows, false).RestingHR
	if gotStatus.Direction == nil || *gotStatus.Direction != "above" || gotStatus.BriefTrendValues != nil {
		t.Fatalf("status-only resting HR trend = %+v", gotStatus)
	}
}

func TestBriefSleepTimingCircularMean(t *testing.T) {
	at := func(h, m, s int) time.Time {
		return time.Date(2026, 3, 10, h, m, s, 0, time.UTC)
	}

	t.Run("across_midnight_symmetric", func(t *testing.T) {
		got := briefSleepTiming([]time.Time{at(23, 30, 0), at(23, 30, 0), at(0, 30, 0), at(0, 30, 0)}, true)
		if got.Nights != 4 || got.MeanBedtime == nil || *got.MeanBedtime != "00:00" || got.SpreadMinutes == nil || *got.SpreadMinutes != 30 {
			t.Fatalf("got = %+v, values = %+v", got, got.BriefSleepTimingValues)
		}
	})

	t.Run("across_midnight_asymmetric", func(t *testing.T) {
		got := briefSleepTiming([]time.Time{at(23, 40, 0), at(23, 50, 0), at(0, 10, 0), at(0, 20, 0), at(23, 55, 0)}, true)
		if got.Nights != 5 || got.MeanBedtime == nil || *got.MeanBedtime != "23:59" || got.SpreadMinutes == nil || *got.SpreadMinutes != 14 {
			t.Fatalf("got = %+v, values = %+v", got, got.BriefSleepTimingValues)
		}
	})

	t.Run("rounds_to_midnight_not_24_00", func(t *testing.T) {
		got := briefSleepTiming([]time.Time{at(23, 59, 40), at(23, 59, 50), at(23, 59, 55)}, true)
		if got.MeanBedtime == nil || *got.MeanBedtime != "00:00" || got.SpreadMinutes == nil || *got.SpreadMinutes != 0 {
			t.Fatalf("got = %+v, values = %+v", got, got.BriefSleepTimingValues)
		}
	})

	t.Run("identical_bedtimes_zero_spread", func(t *testing.T) {
		got := briefSleepTiming([]time.Time{at(23, 15, 0), at(23, 15, 0), at(23, 15, 0)}, true)
		if got.MeanBedtime == nil || *got.MeanBedtime != "23:15" || got.SpreadMinutes == nil || *got.SpreadMinutes != 0 {
			t.Fatalf("got = %+v, values = %+v", got, got.BriefSleepTimingValues)
		}
	})

	t.Run("fewer_than_three_nights_null_values", func(t *testing.T) {
		for _, n := range []int{0, 1, 2} {
			starts := make([]time.Time, n)
			for i := range starts {
				starts[i] = at(23, 30+i*10, 0)
			}
			got := briefSleepTiming(starts, true)
			if got.Nights != n || got.BriefSleepTimingValues == nil || got.MeanBedtime != nil || got.SpreadMinutes != nil {
				t.Fatalf("n=%d: got = %+v, values = %+v", n, got, got.BriefSleepTimingValues)
			}
		}
	})

	t.Run("status_only_keeps_only_nights", func(t *testing.T) {
		got := briefSleepTiming([]time.Time{at(23, 30, 0), at(23, 45, 0), at(0, 15, 0)}, false)
		raw, err := json.Marshal(got)
		if err != nil {
			t.Fatal(err)
		}
		if string(raw) != `{"nights":3}` {
			t.Fatalf("status-only json = %s, want {\"nights\":3}", raw)
		}
	})
}
