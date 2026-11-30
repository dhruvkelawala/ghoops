package score

import "time"

type Load struct {
	ChronicTrimp float64 `json:"chronic_trimp"`
	AcuteTrimp   float64 `json:"acute_trimp"`
	LoadsCounted int     `json:"loads_counted"`
}

// Load returns the load history from closed cycles before date.
func (e *Engine) Load(date string) Load {
	var load Load
	if len(e.minutes) == 0 {
		return load
	}
	first := time.Unix(e.minutes[0].Start, 0).In(e.loc).AddDate(0, 0, -1).Format(time.DateOnly)
	last := time.Unix(e.minutes[len(e.minutes)-1].Start, 0).In(e.loc).Format(time.DateOnly)
	for day := first; day <= last && day < date; day = e.add(day, 1) {
		cycle := e.Cycle(day)
		if cycle.Status != "closed" {
			continue
		}
		strain := e.strain(day, cycle)
		if strain.Trimp == nil || strain.Confidence == nil || *strain.Confidence == "low" {
			continue
		}
		trimp := *strain.Trimp
		if load.LoadsCounted == 0 {
			load.ChronicTrimp, load.AcuteTrimp = trimp, trimp
		} else {
			load.ChronicTrimp += (trimp - load.ChronicTrimp) / StrainLoadChronicDays
			load.AcuteTrimp += (trimp - load.AcuteTrimp) / StrainLoadAcuteDays
		}
		load.LoadsCounted++
	}
	return load
}
