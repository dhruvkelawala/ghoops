package v2report

import (
	"time"

	"github.com/dhruvkelawala/ghoops/internal/store2"
)

type Timezone struct {
	Envelope
	Timezone         *string `json:"timezone"`
	ProviderTimezone *string `json:"provider_timezone"`
	ZonesMatch       *bool   `json:"zones_match"`
	StorePresent     bool    `json:"store_present"`
	Changed          *bool   `json:"changed,omitempty"`
}

func ZoneStatus(state store2.State2, now time.Time) Timezone {
	body := Timezone{Envelope: CommandEnvelope("timezone", now, ""), StorePresent: state.Timezone != ""}
	body.Synthetic = state.Synthetic
	if body.StorePresent {
		body.Timezone = &state.Timezone
	}
	if provider := state.ProviderCalendar(); provider != nil {
		name := provider.Name()
		body.ProviderTimezone = &name
		if body.StorePresent {
			match := name == state.Timezone
			body.ZonesMatch = &match
		}
	}
	return body
}
