package hostname

import (
	"strings"
	"unicode"
	"unicode/utf8"
)

// MaxChars bounds display names in Unicode code points.
const MaxChars = 40

// Clean trims a display name and reports whether it is valid.
func Clean(s string) (string, bool) {
	if !utf8.ValidString(s) || strings.ContainsFunc(s, forbidden) {
		return "", false
	}
	s = strings.TrimSpace(s)
	if s == "" || utf8.RuneCountInString(s) > MaxChars {
		return "", false
	}
	return s, true
}

// Machine returns the machine's display name, or an empty string if unavailable.
func Machine() string {
	return cleanMachineName(machineName())
}

// Resolve prefers a validated config name to the machine's display name.
func Resolve(configured *string) *string {
	if configured != nil {
		return configured
	}
	if name := Machine(); name != "" {
		return &name
	}
	return nil
}

func cleanMachineName(s string) string {
	s = strings.Map(func(r rune) rune {
		if forbidden(r) {
			return -1
		}
		return r
	}, strings.ToValidUTF8(s, ""))
	name := []rune(s)
	if len(name) > MaxChars {
		name = name[:MaxChars]
	}
	return strings.TrimSpace(string(name))
}

func forbidden(r rune) bool {
	return unicode.IsControl(r) || unicode.Is(unicode.Cf, r) || r == '\u2028' || r == '\u2029'
}
