package v2report

import (
	"time"

	"github.com/dhruvkelawala/ghoops/internal/score"
)

func (b *Builder) addWorkoutComparisons(workouts []score.Workout) {
	for _, detected := range []bool{false, true} {
		var first, last time.Time
		var targets []int
		for i, workout := range workouts {
			if (workout.Kind == "detected") != detected || (!detected && workout.Type == nil) {
				continue
			}
			targets = append(targets, i)
			if first.IsZero() || workout.Start.Before(first) {
				first = workout.Start
			}
			if workout.Start.After(last) {
				last = workout.Start
			}
		}
		if len(targets) == 0 {
			continue
		}
		peers := b.engine.WorkoutHistory(workoutHistoryStart(first), last, detected)
		for _, i := range targets {
			workouts[i].Comparison = workoutComparison(workouts[i], peers)
		}
	}
}

func workoutHistoryStart(start time.Time) time.Time {
	return start.UTC().AddDate(0, 0, -score.WorkoutComparisonDays)
}

func workoutComparison(workout score.Workout, peers []score.Workout) *score.WorkoutComparison {
	out := score.WorkoutComparison{Basis: "sport", Sport: workout.Type, WindowDays: score.WorkoutComparisonDays}
	if workout.Kind == "detected" {
		out.Basis, out.Sport = "detected", nil
	}
	from := workoutHistoryStart(workout.Start)
	var strain, hr []float64
	for _, peer := range peers {
		if peer.ID == workout.ID || peer.Start.Before(from) || !peer.Start.Before(workout.Start) {
			continue
		}
		if out.Sport != nil && (peer.Type == nil || *peer.Type != *out.Sport) {
			continue
		}
		if peer.Strain != nil || peer.Avg != nil {
			out.Count++
		}
		if peer.Strain != nil {
			strain = append(strain, *peer.Strain)
		}
		if peer.Avg != nil {
			hr = append(hr, *peer.Avg)
		}
	}
	out.StrainMean, out.StrainSteady = workoutMeanBand(strain, 1)
	out.AvgHRMean, out.AvgHRSteady = workoutMeanBand(hr, 0)
	if out.StrainMean == nil && out.AvgHRMean == nil {
		return nil
	}
	return &out
}

func workoutMeanBand(values []float64, places int) (mean, steady *float64) {
	if len(values) < score.WorkoutComparisonMin {
		return nil, nil
	}
	avg, sd := meanSD(values)
	return ptr(roundPlaces(avg, places)), ptr(roundPlaces(score.ComparisonSteadySD*sd, places+1))
}
