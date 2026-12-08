package serve

import (
	"encoding/json"
	"errors"
	"io"
	"mime"
	"net/http"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/config"
	"github.com/dhruvkelawala/ghoops/internal/v2report"
	"github.com/dhruvkelawala/ghoops/internal/zone"
)

func (h *Handler) putProfile(w http.ResponseWriter, r *http.Request, start time.Time) int {
	fail := func(e *v2report.Error) int {
		w.WriteHeader(*e.HTTP)
		json.NewEncoder(w).Encode(h.errorBody(e, start))
		return *e.HTTP
	}
	if r.Method != http.MethodPut {
		w.Header().Set("Allow", "PUT")
		return fail(v2report.NewError("method_not_allowed"))
	}
	if r.URL.RawQuery != "" || r.URL.ForceQuery {
		return fail(v2report.NewError("invalid_request"))
	}
	media, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || media != "application/json" {
		return fail(v2report.NewError("invalid_request"))
	}
	raw, err := io.ReadAll(io.LimitReader(r.Body, (64<<10)+1))
	if err != nil {
		return fail(v2report.NewError("invalid_request"))
	}
	if len(raw) > 64<<10 {
		return fail(v2report.NewError("payload_too_large"))
	}
	update, err := config.DecodeProfileUpdate(raw)
	if err != nil {
		return fail(profileError(err))
	}
	var builder *v2report.Builder
	_, err = h.settings.Config.Update(r.Context(), func(values *config.Values) error {
		state, _, err := h.load()
		if err != nil {
			return err
		}
		calendar, err := zone.New(state.ReportingTimezone())
		if err != nil {
			return err
		}
		now := calendar.Local(h.settings.Now())
		if err := update.Apply(values, now); err != nil {
			return err
		}
		book, err := h.loadActivities()
		if err != nil {
			return err
		}
		builder, err = v2report.New(state, now, *values, v2report.Options{
			Activities: book.Activities, Edits: book.Edits, SleepEdits: book.SleepEdits, Ratings: book.Ratings,
		})
		return err
	})
	if err != nil {
		h.logKeychainError(err)
		return fail(profileError(err))
	}
	json.NewEncoder(w).Encode(builder.SavedProfile())
	return http.StatusOK
}

func profileError(err error) *v2report.Error {
	var field config.ProfileFieldError
	if errors.As(err, &field) {
		reply := v2report.NewError("invalid_request")
		reply.Message = field.Error()
		return reply
	}
	return v2report.NewError("store_unavailable")
}
