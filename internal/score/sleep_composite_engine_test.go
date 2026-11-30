package score_test

import (
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/config"
)

func TestSleepPerformanceFeedsRecovery(t *testing.T) {
	const now, day = "2026-03-10T14:30:00Z", "2026-03-10"
	state := fixtureState(t, "full")
	plain := engine(t, state, now, config.Defaults())
	edits := []activities.SleepEdit{}
	for _, date := range []string{"2026-03-06", "2026-03-08"} {
		session := plain.SleepDetail(date).Session
		if session == nil {
			t.Fatalf("store_full has no main sleep on %s", date)
		}
		edits = append(edits, activities.SleepEdit{Date: date, Start: session.Start.Add(4 * time.Hour), End: session.End, UpdatedAt: session.End})
	}
	edited := engine(t, state, now, config.Defaults())
	edited.SleepEdits = edits
	sleep := edited.Sleep(day)
	if sleep.Sufficiency.Value == nil || sleep.Performance.Value == nil ||
		*sleep.Performance.Value >= *sleep.Sufficiency.Value {
		t.Fatal("the edited nights should lower Sleep Performance below hours vs. needed")
	}
	performance := *sleep.Performance.Value
	recovery := edited.Recovery(day)
	if recovery.Components == nil || recovery.Components.Sleep != performance ||
		recovery.Inputs.Sleep == nil || *recovery.Inputs.Sleep != performance {
		t.Fatal("Recovery did not use Sleep Performance")
	}
}
