package cli

import (
	"context"
	"errors"
	"os"
	"path/filepath"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
	"github.com/dhruvkelawala/ghoops/internal/zone"
)

func defaultStateDir(home string) string {
	return filepath.Join(home, ".local", "share", "ghealth")
}

func configFile(stateDir string) (config.File, error) {
	home, err := os.UserHomeDir()
	if err != nil {
		return config.File{}, err
	}
	if stateDir == defaultStateDir(home) {
		return config.File{Path: filepath.Join(home, ".config", "ghealth", "config.json")}, nil
	}
	return config.File{Path: filepath.Join(stateDir, "config.json")}, nil
}

func (a *app) configure(ctx context.Context, args []string) error {
	file, err := configFile(a.dir)
	if err != nil {
		return err
	}
	var values config.Values
	switch {
	case len(args) == 1 && args[0] == "show":
		values, err = file.Load()
	case len(args) == 3 && args[0] == "set":
		state, _ := a.recordsStore().Load()
		calendar, calendarErr := zone.New(state.ReportingTimezone())
		if calendarErr != nil {
			return v2report.StoreError(calendarErr)
		}
		values, err = file.Set(ctx, args[1], args[2], calendar.Local(a.now).Year())
	case len(args) == 2 && args[0] == "unset":
		values, err = file.Unset(ctx, args[1])
	default:
		return usageError{"expected config show, set KEY VALUE, or unset KEY"}
	}
	if errors.Is(err, config.ErrInvalid) {
		return usageError{"invalid configuration key or value"}
	}
	if err != nil {
		return err
	}
	return a.emit(v2report.Config{Envelope: a.commandEnvelope("config"), Values: values, Defaults: config.Defaults(), Path: file.Path})
}
