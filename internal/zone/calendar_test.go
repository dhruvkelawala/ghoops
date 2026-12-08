package zone_test

import (
	"encoding/json"
	"os"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/zone"
)

func TestCalendarCases(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/timezone/cases.json")
	if err != nil {
		t.Fatal(err)
	}
	var fixture struct {
		Cases []struct {
			Name, Zone, Date string
			Start, End       time.Time
			Minutes          int
			Dates            map[string]string
			Wall             map[int]time.Time
		}
	}
	if err := json.Unmarshal(raw, &fixture); err != nil {
		t.Fatal(err)
	}
	for _, tc := range fixture.Cases {
		t.Run(tc.Name, func(t *testing.T) {
			cal, err := zone.New(tc.Zone)
			if err != nil {
				t.Fatal(err)
			}
			start, end := cal.Start(tc.Date), cal.End(tc.Date)
			if !start.Equal(tc.Start) || !end.Equal(tc.End) || end.Sub(start) != time.Duration(tc.Minutes)*time.Minute {
				t.Errorf("day = [%s, %s), want [%s, %s) (%d min)", start, end, tc.Start, tc.End, tc.Minutes)
			}
			for instant, want := range tc.Dates {
				at, err := time.Parse(time.RFC3339, instant)
				if err != nil {
					t.Fatal(err)
				}
				if got := cal.DateOf(at); got != want {
					t.Errorf("DateOf(%s) = %s, want %s", at, got, want)
				}
			}
			for minute, want := range tc.Wall {
				if got := cal.Wall(tc.Date, minute); !got.Equal(want) {
					t.Errorf("Wall(%s, %d) = %s, want %s", tc.Date, minute, got, want)
				}
			}
		})
	}
}
