package hostname

import (
	"strings"
	"testing"
)

func TestClean(t *testing.T) {
	for _, tc := range []struct {
		label string
		input string
		want  string
	}{
		{"name", "Studio", "Studio"},
		{"long name", "Studio rack servers in the spare bedroom", "Studio rack servers in the spare bedroom"},
		{"outer whitespace", "\u2002Studio  ", "Studio"},
		{"40 multibyte characters", strings.Repeat("é", 40), strings.Repeat("é", 40)},
		{"41 code points", strings.Repeat("é", 41), ""},
		{"empty", "", ""},
		{"blank", "   ", ""},
		{"line feed", "Stu\ndio", ""},
		{"trailing line break", "Studio\n", ""},
		{"line separator", "Stu\u2028dio", ""},
		{"paragraph separator", "Stu\u2029dio", ""},
		{"format character", "Stu\u200edio", ""},
		{"invalid UTF-8", "Stu\xffdio", ""},
	} {
		t.Run(tc.label, func(t *testing.T) {
			if got, ok := Clean(tc.input); got != tc.want || ok != (tc.want != "") {
				t.Fatal("unexpected display name validation")
			}
		})
	}
}

func TestMachineCleaning(t *testing.T) {
	name := "  Stu\x00\n\u2028\u200e\xffdio "
	if cleanMachineName(name) != "Studio" {
		t.Fatal("machine name kept a forbidden character or outer whitespace")
	}
	name = strings.Repeat("é", 39)
	if cleanMachineName(name+" Studio") != name {
		t.Fatal("machine name was not cut at 40 code points and then trimmed")
	}
}

func TestMachineReturnsAcceptableName(t *testing.T) {
	name := Machine()
	if name == "" {
		return
	}
	if cleaned, ok := Clean(name); !ok || cleaned != name {
		t.Fatal("machine name did not pass display name validation")
	}
}

func TestResolvePrefersConfig(t *testing.T) {
	configured := "Studio"
	if got := Resolve(&configured); got == nil || *got != configured {
		t.Fatal("configured name did not take precedence")
	}
}
