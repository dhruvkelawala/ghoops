//go:build !darwin

package hostname

import (
	"os"
	"strings"
)

func machineName() string {
	name, _ := os.Hostname()
	short, _, _ := strings.Cut(name, ".")
	return short
}
