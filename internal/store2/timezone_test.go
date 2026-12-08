package store2

import (
	"crypto/aes"
	"crypto/cipher"
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"testing"
	"time"

	"github.com/dhruvkelawala/ghoops/internal/health"
	"github.com/dhruvkelawala/ghoops/internal/secure"
	"github.com/dhruvkelawala/ghoops/internal/testutil"
)

func TestLegacyEmptyTimezoneLoadsAndSavesAsLondon(t *testing.T) {
	for _, field := range []string{"", `,"timezone":""`} {
		store := Store{Dir: testutil.Dir(t), Vault: &testutil.Vault{}}
		fresh, err := store.Load()
		if err != nil || fresh.Timezone != "" || Empty().Timezone != "" {
			t.Fatalf("missing file must produce an unset zone: %q, %v", fresh.Timezone, err)
		}
		key, err := secure.CacheKey(store.Dir, store.Vault, true)
		if err != nil {
			t.Fatal(err)
		}
		block, err := aes.NewCipher(key)
		if err != nil {
			t.Fatal(err)
		}
		aead, err := cipher.NewGCM(block)
		if err != nil {
			t.Fatal(err)
		}
		plain := []byte(fmt.Sprintf(`{"schema_version":2,"source":%q%s}`, health.Source, field))
		nonce := make([]byte, aead.NonceSize())
		aad := []byte(header + secure.Service(store.Dir))
		path := filepath.Join(store.Dir, "records-v2.enc")
		if err := os.WriteFile(path, aead.Seal(append([]byte(header), nonce...), nonce, plain, aad), 0600); err != nil {
			t.Fatal(err)
		}
		legacy, err := store.Load()
		if err != nil || legacy.Timezone != "Europe/London" {
			t.Fatalf("legacy reporting zone = %q, %v", legacy.Timezone, err)
		}
		if err := store.Save(legacy, time.Date(2026, 3, 10, 14, 30, 0, 0, time.UTC)); err != nil {
			t.Fatal(err)
		}
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		offset := len(header) + aead.NonceSize()
		saved, err := aead.Open(nil, data[len(header):offset], data[offset:], aad)
		if err != nil {
			t.Fatal(err)
		}
		var state State2
		if err := json.Unmarshal(saved, &state); err != nil || state.Timezone != "Europe/London" {
			t.Fatalf("persisted reporting zone = %q, %v", state.Timezone, err)
		}
	}
}

func TestRetentionUsesTheReportingDate(t *testing.T) {
	now := time.Date(2026, 3, 10, 16, 5, 0, 0, time.UTC)
	state := Empty()
	state.Timezone = "Asia/Singapore"
	state.HRMinutes = []MinuteDay{{Date: "2025-02-03"}, {Date: "2025-02-04"}}
	store := Store{Dir: testutil.Dir(t), Vault: &testutil.Vault{}}
	if err := store.Save(state, now); err != nil {
		t.Fatal(err)
	}
	loaded, err := store.Load()
	if err != nil {
		t.Fatal(err)
	}
	if len(loaded.HRMinutes) != 1 || loaded.HRMinutes[0].Date != "2025-02-04" {
		t.Fatal("retention must count 400 days back from 2026-03-11 in Singapore")
	}
}
