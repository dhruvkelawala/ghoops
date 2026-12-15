package cli

import (
	"context"
	"errors"
	"flag"
	"io"
	"net/url"
	"os"
	"path/filepath"

	"github.com/dhruvkelawala/ghoops/internal/activities"
	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/hostname"
	"github.com/dhruvkelawala/ghoops/internal/journal"
	"github.com/dhruvkelawala/ghoops/internal/secure"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func (a *app) readV2(ctx context.Context, kind string, args []string) error {
	params, err := readParameters(kind, args)
	if err != nil {
		return err
	}
	format := "json"
	noNote := false
	if kind == "brief" {
		if values, ok := params["format"]; ok {
			format = values[0]
			params.Del("format")
		}
		if values, ok := params["no-note"]; ok {
			noNote = values[0] == "true"
			params.Del("no-note")
		}
		switch format {
		case "json":
			if noNote {
				e := v2report.NewError("invalid_request")
				e.Message = "--no-note requires --format text"
				return e
			}
		case "text":
			if a.json {
				e := v2report.NewError("invalid_request")
				e.Message = "format text cannot be combined with --json"
				return e
			}
			params.Set("include_values", "true")
		default:
			e := v2report.NewError("invalid_request")
			e.Message = "format must be json or text"
			return e
		}
	}
	builder, err := a.builder(ctx, kind == "journal" || kind == "snapshot")
	if err != nil {
		return err
	}
	body, err := builder.Build(kind, params)
	if err != nil {
		return err
	}
	if kind == "brief" && format == "text" {
		_, err = io.WriteString(a.out, v2report.FormatBriefTextWithOptions(body.(v2report.Brief), v2report.BriefTextOptions{NoNote: noNote}))
		return err
	}
	return a.emit(body)
}

// builder loads the store, config, activities and, when asked, the journal for a v2 body.
func (a *app) builder(ctx context.Context, withJournal bool) (*v2report.Builder, error) {
	state, profileID, err := a.recordsStore().LoadWithProfile()
	if err != nil {
		return nil, v2report.StoreError(err)
	}
	options, cfg, err := a.reportOptions(ctx)
	if err != nil {
		return nil, err
	}
	options.Server.ProfileID = profileID
	book, err := (activities.Store{Dir: a.dir, Vault: a.store.Vault}).Load()
	options.Activities, options.Edits, options.SleepEdits, options.Ratings = book.Activities, book.Edits, book.SleepEdits, book.Ratings
	if err != nil {
		return nil, v2report.StoreError(err)
	}
	if withJournal {
		if options.Journal, err = (journal.Store{Dir: a.dir, Vault: a.store.Vault}).Load(); err != nil {
			return nil, v2report.StoreError(err)
		}
	}
	return v2report.New(state, a.now, cfg, options)
}

func (a *app) recordsStore() store2.Store {
	return store2.Store{Dir: a.dir, Vault: a.store.Vault}
}

func (a *app) commandEnvelope(kind string) v2report.Envelope {
	state, _ := a.recordsStore().Load()
	return v2report.CommandEnvelope(kind, a.now, state.ReportingTimezone())
}

func readParameters(kind string, args []string) (url.Values, error) {
	f := flags(kind)
	switch kind {
	case "heart_rate":
		f.String("date", "", "")
		f.String("start", "", "")
		f.String("end", "", "")
	case "day", "sleep", "week":
		f.String("date", "", "")
	case "brief":
		f.String("date", "", "")
		f.Bool("include-values", false, "")
		f.String("part", "morning", "")
		f.String("format", "json", "")
		f.Bool("no-note", false, "")
	case "days", "workouts":
		addRange(f, 30)
	case "journal":
		f.String("days", "", "")
	}
	if err := parse(f, args); err != nil {
		return nil, err
	}
	params := url.Values{}
	f.Visit(func(flag *flag.Flag) {
		name := flag.Name
		if name == "include-values" {
			name = "include_values"
		}
		params.Set(name, flag.Value.String())
	})
	return params, nil
}

func (a *app) reportOptions(ctx context.Context) (v2report.Options, config.Values, error) {
	file, err := configFile(a.dir)
	if err != nil {
		return v2report.Options{}, config.Values{}, err
	}
	cfg, err := file.Load()
	if err != nil {
		return v2report.Options{}, config.Values{}, err
	}
	options, err := a.baseReportOptions(ctx)
	if err == nil {
		options.Server.HostName = hostname.Resolve(cfg.HostName)
	}
	return options, cfg, err
}

func (a *app) baseReportOptions(ctx context.Context) (v2report.Options, error) {
	status, err := a.auth.Status(ctx)
	if errors.Is(err, secure.ErrKeychainAccess) {
		return v2report.Options{}, err
	}
	auth := v2report.Auth{Authorized: status.Authorized, State: status.State, Refreshable: status.Refreshable, Missing: status.MissingScopes, Partial: status.PartialPermissions}
	if err != nil {
		auth.State = "unavailable"
	}
	home, _ := os.UserHomeDir()
	installed := a.dir == defaultStateDir(home)
	if installed {
		for _, label := range []string{"io.ghealth.collect", "io.ghealth.serve"} {
			info, err := os.Stat(filepath.Join(home, "Library", "LaunchAgents", label+".plist"))
			installed = installed && err == nil && info.Mode().IsRegular()
		}
	}
	return v2report.Options{Auth: auth, ScheduleInstalled: installed, Server: v2report.Server{Version: a.options.Version, Revision: a.options.Revision}}, nil
}
