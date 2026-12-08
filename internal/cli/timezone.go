package cli

import (
	"fmt"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/journal"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
	"github.com/dhruvkelawala/ghoops/internal/zone"
)

func (a *app) timezone(args []string) error {
	switch {
	case len(args) == 1 && args[0] == "show":
		state, err := a.recordsStore().Load()
		if err != nil {
			return v2report.StoreError(err)
		}
		return a.emitTimezone(v2report.ZoneStatus(state, a.now))
	case len(args) == 2 && args[0] == "set":
		return a.setTimezone(args[1])
	default:
		return usageError{"expected timezone show or timezone set <Area/City>"}
	}
}

func (a *app) setTimezone(name string) error {
	calendar, err := zone.New(name)
	if err != nil {
		return timezoneRequestError("invalid zone")
	}
	store := a.recordsStore()
	state, err := store.Load()
	if err != nil {
		return v2report.StoreError(err)
	}
	changed := false
	if state.Timezone == calendar.Name() {
		body := v2report.ZoneStatus(state, a.now)
		body.Changed = &changed
		return a.emitTimezone(body)
	}

	unlock, err := store.Lock()
	if err != nil {
		return err
	}
	defer unlock()
	state, err = store.Load()
	if err != nil {
		return v2report.StoreError(err)
	}
	if state.Timezone != calendar.Name() {
		if err := a.requireEmptyTimezoneStore(state); err != nil {
			return err
		}
		state.Timezone = calendar.Name()
		if err := store.Save(state, a.now); err != nil {
			return v2report.StoreError(err)
		}
		changed = true
	}
	body := v2report.ZoneStatus(state, a.now)
	body.Changed = &changed
	return a.emitTimezone(body)
}

func (a *app) requireEmptyTimezoneStore(state store2.State2) error {
	const occupied = "ghoops can't change the zone of a store that holds data yet."
	if len(state.Records)+len(state.HRMinutes)+len(state.DailyRollups)+len(state.Coverage)+len(state.Runs) > 0 {
		return timezoneRequestError(occupied)
	}
	book, err := (activities.Store{Dir: a.dir, Vault: a.store.Vault}).Load()
	if err != nil {
		return v2report.StoreError(err)
	}
	if len(book.Activities)+len(book.Edits)+len(book.SleepEdits)+len(book.Ratings) > 0 {
		return timezoneRequestError(occupied)
	}
	answers, err := (journal.Store{Dir: a.dir, Vault: a.store.Vault}).Load()
	if err != nil {
		return v2report.StoreError(err)
	}
	if answers.StartedOn != nil || len(answers.Entries)+len(answers.EnabledSince) > 0 {
		return timezoneRequestError(occupied)
	}
	return nil
}

func timezoneRequestError(message string) error {
	err := v2report.NewError("invalid_request")
	err.Message = message
	return err
}

func (a *app) emitTimezone(body v2report.Timezone) error {
	if a.json {
		return a.emit(body)
	}
	reporting, provider := "unset", "unknown"
	if body.Timezone != nil {
		reporting = *body.Timezone
	}
	if body.ProviderTimezone != nil {
		provider = *body.ProviderTimezone
	}
	_, err := fmt.Fprintf(a.out, "Time zone: %s (Google Health: %s).\n", reporting, provider)
	return err
}
