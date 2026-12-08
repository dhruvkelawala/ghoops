package v2report

import (
	"errors"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/secure"
)

type Error struct {
	Code    string `json:"code"`
	Message string `json:"message"`
	HTTP    *int   `json:"http_status"`
}

func (e *Error) Error() string { return e.Message }
func NewError(code string) *Error {
	status, message := 500, "An internal error occurred."
	switch code {
	case "invalid_request":
		status, message = 400, "Invalid request parameters."
	case "date_out_of_range":
		status, message = 400, "The requested date range is not available."
	case "unauthorized":
		status, message = 401, "A valid pairing token is required."
	case "not_found":
		status, message = 404, "The requested resource was not found."
	case "method_not_allowed":
		status, message = 405, "This method is not allowed for this resource."
	case "conflict":
		status, message = 409, "This activity ID already has a different body."
	case "payload_too_large":
		status, message = 413, "Request body exceeds 64 KiB."
	case "rate_limited":
		status, message = 429, "Too many failed authentication attempts."
	case "store_unavailable":
		status, message = 503, "The local store is unavailable."
	case "storage_full":
		status, message = 507, "The activity file is full. Run ghoops activities compact."
	case "timezone_unknown":
		return &Error{Code: code, Message: "Set your time zone first: ghoops timezone set <Area/City>."}
	case "collect_in_progress":
		return &Error{Code: code, Message: "Another collection is in progress."}
	case "collect_failed":
		return &Error{Code: code, Message: "Collection was incomplete."}
	case "permission_missing":
		return &Error{Code: code, Message: "TCX export needs the location.readonly scope; run ghoops auth login"}
	default:
		code = "internal"
	}
	return &Error{Code: code, Message: message, HTTP: &status}
}

func StoreError(err error) *Error {
	response := NewError("store_unavailable")
	if errors.Is(err, secure.ErrKeychainAccess) {
		response.Message = err.Error()
	}
	return response
}

type ErrorBody struct {
	Envelope
	Timezone *string `json:"timezone"`
	Error    *Error  `json:"error"`
}

const SchemaVersion = 3

func (e *Error) Body(now time.Time, timezone string) ErrorBody {
	body := ErrorBody{Envelope: CommandEnvelope("error", now, timezone), Error: e}
	if timezone != "" {
		body.Timezone = &timezone
	}
	return body
}
func CommandEnvelope(kind string, now time.Time, timezone string) Envelope {
	return Envelope{Version: SchemaVersion, Kind: kind, Source: health.Source, GeneratedAt: now.UTC(), Timezone: timezone}
}
