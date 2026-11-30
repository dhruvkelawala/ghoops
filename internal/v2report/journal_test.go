package v2report_test

import (
	"encoding/json"
	"net/url"
	"os"
	"testing"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/journal"
	"github.com/dhruvkelawala/ghoops/internal/store2"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
)

func journalBuilder(t *testing.T, bookName string) *v2report.Builder {
	t.Helper()
	raw, err := os.ReadFile("../../fixtures/v2/inputs/store_full.json")
	if err != nil {
		t.Fatal(err)
	}
	var state store2.State2
	if err = json.Unmarshal(raw, &state); err != nil {
		t.Fatal(err)
	}
	var book journal.Book
	if bookName != "" {
		if raw, err = os.ReadFile("../../fixtures/v2/journal/book_" + bookName + ".json"); err != nil {
			t.Fatal(err)
		}
		if err = json.Unmarshal(raw, &book); err != nil {
			t.Fatal(err)
		}
	}
	b, err := v2report.New(state, fixtureTime("2026-03-10T14:30:00Z"), config.Defaults(), v2report.Options{Journal: book, Auth: v2report.Auth{Authorized: true, State: "authorized", Refreshable: true, Missing: []string{}}, ScheduleInstalled: true, Server: v2report.Server{Version: "0.2.0", Revision: "synthetic"}})
	if err != nil {
		t.Fatal(err)
	}
	return b
}

func TestJournalGoldens(t *testing.T) {
	for _, tc := range []struct{ golden, book string }{{"journal_basic", "basic"}, {"journal_empty", ""}} {
		t.Run(tc.golden, func(t *testing.T) {
			got, err := journalBuilder(t, tc.book).Build("journal", url.Values{})
			if err != nil {
				t.Fatal(err)
			}
			path := "../../fixtures/v2/journal/" + tc.golden + ".json"
			if *updateGoldens {
				raw, err := json.MarshalIndent(got, "", "  ")
				if err != nil {
					t.Fatal(err)
				}
				if err = os.WriteFile(path, append(raw, '\n'), 0644); err != nil {
					t.Fatal(err)
				}
			}
			want, err := os.ReadFile(path)
			if err != nil {
				t.Fatal(err)
			}
			testutil.CompareJSON(t, got, want, false)
		})
	}
}

func TestJournalSilenceVectors(t *testing.T) {
	raw, err := os.ReadFile("../../fixtures/v2/scores/journal.json")
	if err != nil {
		t.Fatal(err)
	}
	var file struct {
		Cases []struct {
			Name, Book, Key string
			YesMornings     int `json:"yes_mornings"`
			NoMornings      int `json:"no_mornings"`
		} `json:"silence_cases"`
	}
	if err := json.Unmarshal(raw, &file); err != nil || len(file.Cases) == 0 {
		t.Fatal("cannot read silence vectors", err)
	}
	for _, c := range file.Cases {
		t.Run(c.Name, func(t *testing.T) {
			for _, row := range journalBuilder(t, c.Book).Journal(v2report.JournalDefaultDays).Impact.Behaviours {
				if row.Key == c.Key {
					if row.YesMornings != c.YesMornings || row.NoMornings != c.NoMornings {
						t.Fatalf("%s: got %d yes and %d no, want %d yes and %d no", c.Key, row.YesMornings, row.NoMornings, c.YesMornings, c.NoMornings)
					}
					return
				}
			}
			t.Fatalf("missing impact for %s", c.Key)
		})
	}
}

func TestJournalNeverReachesAgentBodies(t *testing.T) {
	with, without := journalBuilder(t, "basic"), journalBuilder(t, "")
	type request struct {
		kind   string
		params url.Values
	}
	var requests []request
	for _, kind := range []string{"day", "days", "status", "sleep", "workouts"} {
		requests = append(requests, request{kind, url.Values{}})
	}
	for _, part := range []string{"morning", "evening", "week"} {
		requests = append(requests,
			request{"brief", url.Values{"part": {part}}},
			request{"brief", url.Values{"part": {part}, "include_values": {"true"}}},
		)
	}
	for _, req := range requests {
		a, err := with.Build(req.kind, req.params)
		if err != nil {
			t.Fatal(err)
		}
		b, err := without.Build(req.kind, req.params)
		if err != nil {
			t.Fatal(err)
		}
		x, _ := json.Marshal(a)
		y, _ := json.Marshal(b)
		if string(x) != string(y) {
			t.Fatalf("%s %v changes when a journal exists", req.kind, req.params)
		}
	}
}
