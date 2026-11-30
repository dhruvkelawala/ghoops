package v2report

import (
	"errors"
	"net/url"
	"strconv"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/journal"
	"github.com/dhruvkelawala/ghoops/internal/score"
)

// JournalBehaviour is an enabled behaviour in the journal body (journal-spec §6.1).
type JournalBehaviour struct {
	Key      string `json:"key"`
	Name     string `json:"name"`
	Question string `json:"question"`
}

// Journal is the `journal` body: `ghoops journal show` and `GET /v2/journal`.
type Journal struct {
	Envelope
	DefaultDate string             `json:"default_date"`
	From        string             `json:"from"`
	To          string             `json:"to"`
	StartedOn   *string            `json:"started_on"`
	Behaviours  []JournalBehaviour `json:"behaviours"`
	Entries     []journal.Entry    `json:"entries"`
	Impact      JournalImpact      `json:"impact"`
}

// JournalImpact is `journal.impact` (journal-spec §4, §6.3): one row per enabled behaviour.
type JournalImpact struct {
	From       string                `json:"from"`
	To         string                `json:"to"`
	Behaviours []score.JournalImpact `json:"behaviours"`
}

// JournalEntryResponse answers `journal set` and `PUT /v2/journal/<date>`.
type JournalEntryResponse struct {
	Envelope
	Date  string         `json:"date"`
	Entry *journal.Entry `json:"entry"`
}

// JournalCatalogueRow is one row of `journal behaviours`.
type JournalCatalogueRow struct {
	Key      string `json:"key"`
	Name     string `json:"name"`
	Question string `json:"question"`
	Enabled  bool   `json:"enabled"`
	Default  bool   `json:"default"`
}

// JournalBehaviours is the `journal_behaviours` body.
type JournalBehaviours struct {
	Envelope
	Behaviours []JournalCatalogueRow `json:"behaviours"`
}

// JournalDays is the default and largest `days` of the journal body.
const (
	JournalDefaultDays = 30
	JournalMaxDays     = 90
)

func (b *Builder) journal(params url.Values) (Journal, error) {
	days := JournalDefaultDays
	if value := params.Get("days"); value != "" {
		n, err := strconv.Atoi(value)
		if err != nil || n < 1 {
			return Journal{}, invalidParameter("days")
		}
		if n > JournalMaxDays {
			return Journal{}, NewError("date_out_of_range")
		}
		days = n
	}
	return b.Journal(days), nil
}

// Journal builds the journal body for the days ending on the default date.
func (b *Builder) Journal(days int) Journal {
	to := b.engine.DefaultDate()
	from := b.engine.Date(to).AddDate(0, 0, 1-days).Format("2006-01-02")
	envelope := b.envelope("journal")
	envelope.Config, envelope.Constants = nil, nil
	book := b.options.Journal
	body := Journal{Envelope: envelope, DefaultDate: to, From: from, To: to, StartedOn: book.StartedOn, Behaviours: []JournalBehaviour{}, Entries: []journal.Entry{}}
	for _, behaviour := range book.Enabled() {
		body.Behaviours = append(body.Behaviours, JournalBehaviour{behaviour.Key, behaviour.Name, behaviour.Question})
	}
	for _, entry := range book.Entries {
		if from <= entry.Date && entry.Date <= to {
			body.Entries = append(body.Entries, entry)
		}
	}
	body.Impact = b.journalImpact(to)
	return body
}

func (b *Builder) journalImpact(to string) JournalImpact {
	end := b.engine.Date(to)
	start := end.AddDate(0, 0, 1-score.JournalWindowDays)
	impact := JournalImpact{From: start.Format(time.DateOnly), To: to, Behaviours: []score.JournalImpact{}}
	book := b.options.Journal
	type samples struct {
		key, silenceStarts string
		yes, no            []float64
	}
	var groups []samples
	for _, behaviour := range book.Enabled() {
		groups = append(groups, samples{key: behaviour.Key, silenceStarts: book.SilenceStarts(behaviour.Key)})
	}
	for morning := start; !morning.After(end); morning = morning.AddDate(0, 0, 1) {
		evening := morning.AddDate(0, 0, -1).Format(time.DateOnly)
		var answers map[string]bool
		if entry := book.Entry(evening); entry != nil {
			answers = entry.Answers
		}
		date := morning.Format(time.DateOnly)
		for i := range groups {
			group := &groups[i]
			answer, explicit := answers[group.key]
			if !explicit && (group.silenceStarts == "" || evening < group.silenceStarts) {
				continue
			}
			value := b.recovery(date).Value
			if value == nil {
				continue
			}
			if answer {
				group.yes = append(group.yes, *value)
			} else {
				group.no = append(group.no, *value)
			}
		}
	}
	for _, group := range groups {
		impact.Behaviours = append(impact.Behaviours, score.ComputeJournalImpact(group.key, group.yes, group.no))
	}
	return impact
}

// DefaultDate is the ghoops day the builder's engine reports (scores.md §3.1).
func (b *Builder) DefaultDate() string { return b.engine.DefaultDate() }

// JournalCatalogue lists every catalogue behaviour with its state.
func JournalCatalogue(book journal.Book, envelope Envelope) JournalBehaviours {
	on := map[string]bool{}
	for _, behaviour := range book.Enabled() {
		on[behaviour.Key] = true
	}
	rows := []JournalCatalogueRow{}
	for _, behaviour := range journal.Catalogue {
		rows = append(rows, JournalCatalogueRow{behaviour.Key, behaviour.Name, behaviour.Question, on[behaviour.Key], behaviour.Default})
	}
	return JournalBehaviours{Envelope: envelope, Behaviours: rows}
}

// JournalError maps journal store errors to contract errors.
func JournalError(err error) *Error {
	var field *journal.ValidationError
	switch {
	case errors.As(err, &field):
		e := NewError("invalid_request")
		e.Message = field.Error()
		return e
	case errors.Is(err, journal.ErrChanged):
		e := NewError("conflict")
		e.Message = err.Error()
		return e
	case errors.Is(err, journal.ErrNotFound):
		return NewError("not_found")
	case errors.Is(err, journal.ErrCapacity):
		return NewError("storage_full")
	default:
		return StoreError(err)
	}
}
