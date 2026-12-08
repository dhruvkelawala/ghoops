package collect

import (
	"errors"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/zone"
)

var ErrInvalidRange = errors.New("invalid collection date range")

type DateRange struct {
	Days     int
	From, To string
}

func (r DateRange) bounds(calendar zone.Calendar, today string) (time.Time, time.Time, error) {
	from, to := r.From, r.To
	if from == "" && to == "" {
		if r.Days < 1 || r.Days > 90 {
			return time.Time{}, time.Time{}, ErrInvalidRange
		}
		from, to = calendar.Add(today, 1-r.Days), today
	}
	if !validDate(from) || !validDate(to) || from > to || to > today || calendar.Add(from, 89) < to {
		return time.Time{}, time.Time{}, ErrInvalidRange
	}
	return calendar.Start(from), calendar.End(to), nil
}

func validDate(date string) bool {
	d, err := time.Parse(time.DateOnly, date)
	return err == nil && d.Format(time.DateOnly) == date
}
