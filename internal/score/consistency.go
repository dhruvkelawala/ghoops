package score

import (
	"math"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/health"
)

const consistencyPeriod = 24 * time.Hour

func (e *Engine) consistency(date string, main *health.Sleep) Consistency {
	out := Consistency{Rating: Rating{Status: "unavailable", Reason: ptr("insufficient_nights")}}
	var valid [ConsistencyDays]bool
	for k := range valid {
		valid[k] = e.main[e.add(date, -k)] != nil
		if valid[k] {
			out.Nights++
		}
	}
	if main == nil {
		return out
	}
	var ends [ConsistencyDays]time.Time
	wake := e.calendar.Local(main.Interval.End.Truncate(time.Minute))
	ends[0] = wake
	for k := 1; k < len(ends); k++ {
		ends[k] = wake.AddDate(0, 0, -k)
		if valid[k-1] && valid[k] {
			out.Pairs++
		}
	}
	if out.Pairs < ConsistencyMinPairs {
		return out
	}
	asleep := e.sleepMinutes(ends[len(ends)-1].Add(-consistencyPeriod), wake)
	matches, compared := 0, 0
	for k := 1; k < len(ends); k++ {
		if !valid[k-1] || !valid[k] {
			continue
		}
		previousStart := ends[k].Add(-consistencyPeriod)
		for minute := ends[k-1].Add(-consistencyPeriod); minute.Before(ends[k-1]); minute = minute.Add(time.Minute) {
			partner := previousWallMinute(minute)
			if partner.Before(previousStart) || !partner.Before(ends[k]) || partner.Hour() != minute.Hour() || partner.Minute() != minute.Minute() {
				continue
			}
			compared++
			if asleep.has(minute) == asleep.has(partner) {
				matches++
			}
		}
	}
	sri := 200*float64(matches)/float64(compared) - 100
	value := math.Round(clamp(sri, 0, 100))
	out.Rating = Rating{Value: &value, Band: band(value, ConsistencyHighMin, ConsistencyMediumMin), Status: "ok"}
	out.SRI = ptr(round(sri, 1))
	return out
}

// Prefer the minute exactly 24 hours earlier when the clock repeats an hour.
func previousWallMinute(minute time.Time) time.Time {
	partner := minute.Add(-consistencyPeriod)
	if partner.Hour() == minute.Hour() {
		return partner
	}
	return minute.AddDate(0, 0, -1)
}

type sleepMinuteMask struct {
	start, end time.Time
	asleep     []bool
}

func (e *Engine) sleepMinutes(start, end time.Time) sleepMinuteMask {
	mask := sleepMinuteMask{start: start, end: end, asleep: make([]bool, int(end.Sub(start)/time.Minute))}
	for date, rows := range e.points["sleep"] {
		for _, row := range rows {
			night := row.point.Sleep
			if night == nil {
				continue
			}
			if night != e.main[date] {
				mask.mark(night.Interval.Start, night.Interval.End)
				continue
			}
			night = e.sleep(date)
			if night.Interval.Start.Before(end) && night.Interval.End.After(start) {
				cursor := night.Interval.Start
				for _, segment := range sleepWindow(night).Segments {
					if segment.Stage == "awake" {
						mask.mark(cursor, segment.Start)
						cursor = later(cursor, segment.End)
					}
				}
				mask.mark(cursor, night.Interval.End)
			}
		}
	}
	return mask
}

func (w sleepMinuteMask) mark(start, end time.Time) {
	start, end = later(start, w.start), earlier(end, w.end)
	if !start.Before(end) {
		return
	}
	// Count the UTC minute starts in [start, end), even for sub-minute stages.
	first := int((start.Sub(w.start) + time.Minute - 1) / time.Minute)
	last := int((end.Sub(w.start) + time.Minute - 1) / time.Minute)
	for i := first; i < last; i++ {
		w.asleep[i] = true
	}
}

func (w sleepMinuteMask) has(minute time.Time) bool {
	return w.asleep[int(minute.Sub(w.start)/time.Minute)]
}
