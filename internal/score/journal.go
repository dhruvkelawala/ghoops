package score

import "math"

const (
	JournalWindowDays = 90
	JournalMinAnswers = 10
	JournalSEFactor   = 2.0
)

// JournalConstants is `score_constants.journal`.
type JournalConstants struct {
	WindowDays int     `json:"window_days"`
	MinAnswers int     `json:"min_answers"`
	SEFactor   float64 `json:"se_factor"`
}

// JournalImpact is one behaviour's relation to the next morning's Recovery.
type JournalImpact struct {
	Key         string   `json:"key"`
	Status      string   `json:"status"`
	YesMornings int      `json:"yes_mornings"`
	NoMornings  int      `json:"no_mornings"`
	YesMean     *float64 `json:"yes_mean"`
	NoMean      *float64 `json:"no_mean"`
	Difference  *float64 `json:"difference"`
	SE          *float64 `json:"se"`
	Direction   *string  `json:"direction"`
}

// ComputeJournalImpact compares reported Recovery after "yes" and "no" (journal-spec §4).
func ComputeJournalImpact(key string, yes, no []float64) JournalImpact {
	out := JournalImpact{Key: key, Status: "insufficient", YesMornings: len(yes), NoMornings: len(no)}
	if len(yes) < JournalMinAnswers || len(no) < JournalMinAnswers {
		return out
	}
	y, vy := journalMeanVariance(yes)
	n, vn := journalMeanVariance(no)
	difference := y - n
	se := math.Sqrt(vy/float64(len(yes)) + vn/float64(len(no)))
	out.Status = "unclear"
	out.YesMean, out.NoMean = ptr(round(y, 1)), ptr(round(n, 1))
	out.Difference, out.SE = ptr(round(difference, 1)), ptr(round(se, 1))
	if difference != 0 && math.Abs(difference) >= JournalSEFactor*se {
		direction := "higher"
		if difference < 0 {
			direction = "lower"
		}
		out.Status, out.Direction = "ok", &direction
	}
	return out
}

func journalMeanVariance(values []float64) (mean, variance float64) {
	for _, value := range values {
		mean += value
	}
	mean /= float64(len(values))
	for _, value := range values {
		difference := value - mean
		variance += difference * difference
	}
	return mean, variance / float64(len(values)-1)
}
