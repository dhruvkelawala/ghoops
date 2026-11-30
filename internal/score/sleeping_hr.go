package score

import (
	"time"

	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/store2"
)

const (
	SleepingHRMinMinutes        = 180
	SleepingHRDaytimeMinMinutes = 360
	overnightHRBucket           = 5 * time.Minute
)

func (e *Engine) sleepingHR(date string, main *health.Sleep, segments []Segment) SleepingHR {
	if main == nil {
		return SleepingHR{Status: "unavailable", Reason: ptr("no_sleep")}
	}
	asleep := e.sleepingMinutes(main.Interval, segments)
	if len(asleep) < SleepingHRMinMinutes {
		return SleepingHR{Status: "insufficient", Reason: ptr("low_coverage")}
	}

	out := SleepingHR{Status: "ok", AsleepCoveredMinutes: ptr(len(asleep)), DaytimeCoveredMinutes: ptr(0)}
	for _, bucket := range e.overnightHR(main.Interval) {
		if !bucket.T.Before(main.Interval.Start) && (out.Lowest == nil || bucket.BPM < *out.Lowest) {
			out.Lowest, out.LowestAt = ptr(bucket.BPM), ptr(bucket.T)
		}
	}
	var afterLowest int64
	if out.LowestAt != nil {
		afterLowest = out.LowestAt.Add(overnightHRBucket).Unix()
	}
	resting := e.RestingHR(date)
	nBelow, nAfter := 0, 0
	sum := 0.0
	for _, minute := range asleep {
		sum += minute.Avg
		if resting != nil && minute.Avg < *resting {
			nBelow++
		}
		if out.LowestAt != nil && minute.Start >= afterLowest {
			nAfter++
		}
	}
	mean := sum / float64(len(asleep))
	out.Mean = ptr(int(round(mean, 0)))
	if out.LowestAt != nil {
		out.AsleepAfterLowestMinutes = ptr(nAfter)
	}
	if resting != nil {
		out.Resting = ptr(int(*resting))
		out.BelowRestingPct = ptr(int(round(100*float64(nBelow)/float64(len(asleep)), 0)))
	}

	if previous := e.sleep(e.add(date, -1)); previous != nil {
		daytime, _ := e.window(previous.Interval.End, main.Interval.Start)
		out.DaytimeCoveredMinutes = ptr(len(daytime))
		if len(daytime) >= SleepingHRDaytimeMinMinutes {
			sum := 0.0
			for _, minute := range daytime {
				sum += minute.Avg
			}
			dayMean := sum / float64(len(daytime))
			out.DaytimeMean = ptr(int(round(dayMean, 0)))
			if dayMean > 0 {
				out.DropFromDaytimePct = ptr(int(round(100*(dayMean-mean)/dayMean, 0)))
			}
		}
	}
	return out
}

func (e *Engine) sleepingMinutes(interval health.Interval, segments []Segment) []store2.Minute {
	minutes, _ := e.window(interval.Start, interval.End)
	awake := make([]Segment, 0, len(segments))
	for _, segment := range segments {
		if segment.Stage == "awake" {
			awake = append(awake, segment)
		}
	}
	asleep := minutes[:0]
	for _, minute := range minutes {
		at := time.Unix(minute.Start, 0)
		for len(awake) > 0 && !at.Before(awake[0].End) {
			awake = awake[1:]
		}
		if len(awake) == 0 || at.Before(awake[0].Start) {
			asleep = append(asleep, minute)
		}
	}
	return asleep
}

func (e *Engine) overnightHR(interval health.Interval) []HRPoint {
	start := interval.Start.Truncate(time.Minute)
	minutes, _ := e.window(start, interval.End)
	bucketSeconds := int64(overnightHRBucket / time.Second)
	points := []HRPoint{}
	for i := 0; i < len(minutes); {
		bucket := (minutes[i].Start - start.Unix()) / bucketSeconds
		sum, count := 0.0, 0
		for i < len(minutes) && (minutes[i].Start-start.Unix())/bucketSeconds == bucket {
			sum += minutes[i].Avg
			count++
			i++
		}
		points = append(points, HRPoint{start.Add(time.Duration(bucket) * overnightHRBucket), int(round(sum/float64(count), 0))})
	}
	return points
}

func (e *Engine) hrvDetail(date string) HRVDetail {
	const record = "daily-heart-rate-variability"
	average, _ := e.metricValue(date, record)
	points := e.points[record][date]
	deep, _ := dailyValue(points, func(p health.Point) *float64 {
		if p.DailyHRV == nil {
			return nil
		}
		return number(p.DailyHRV.DeepRMSSD)
	})
	entropy, _ := dailyValue(points, func(p health.Point) *float64 {
		if p.DailyHRV == nil {
			return nil
		}
		return number(p.DailyHRV.Entropy)
	})
	return HRVDetail{Average: rounded(average, hrvPlaces), DeepSleep: rounded(deep, 0), Entropy: rounded(entropy, 1)}
}
