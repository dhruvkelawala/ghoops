package zone

import (
	"fmt"
	"time"
	_ "time/tzdata"
)

type Calendar struct {
	loc *time.Location
}

func New(name string) (Calendar, error) {
	if name == "" || name == "Local" {
		return Calendar{}, fmt.Errorf("invalid zone %q", name)
	}
	loc, err := time.LoadLocation(name)
	return Calendar{loc: loc}, err
}

func (c Calendar) Name() string { return c.loc.String() }

func (c Calendar) Local(t time.Time) time.Time { return t.In(c.loc) }

func (c Calendar) DateOf(t time.Time) string { return c.Local(t).Format(time.DateOnly) }

func (c Calendar) Today(now time.Time) string { return c.DateOf(now) }

func (c Calendar) Add(date string, days int) string {
	d, _ := time.Parse(time.DateOnly, date)
	return d.AddDate(0, 0, days).Format(time.DateOnly)
}

// Start returns the first instant of the civil date, even if midnight is skipped or repeated.
func (c Calendar) Start(date string) time.Time {
	at := c.Wall(date, 0)
	start, _ := at.ZoneBounds()
	if !start.IsZero() {
		_, offset := at.Zone()
		_, previousOffset := start.Add(-time.Nanosecond).Zone()
		earlier := at.Add(time.Duration(offset-previousOffset) * time.Second)
		if earlier.Before(start) && earlier.Format(time.DateTime) == date+" 00:00:00" {
			return earlier
		}
	}
	return at
}

func (c Calendar) End(date string) time.Time { return c.Start(c.Add(date, 1)) }

// Wall keeps Go's choice for repeated times and returns the jump instant for skipped times.
func (c Calendar) Wall(date string, minutes int) time.Time {
	d, err := time.Parse(time.DateOnly, date)
	if err != nil {
		return time.Time{}
	}
	want := d.Add(time.Duration(minutes) * time.Minute)
	at := time.Date(want.Year(), want.Month(), want.Day(), want.Hour(), want.Minute(), 0, 0, c.loc)
	_, offset := at.Zone()
	wall := at.UTC().Add(time.Duration(offset) * time.Second)
	switch {
	case wall.After(want):
		start, _ := at.ZoneBounds()
		return start
	case wall.Before(want):
		_, end := at.ZoneBounds()
		return end
	default:
		return at
	}
}
