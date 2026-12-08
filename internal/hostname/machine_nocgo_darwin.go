//go:build darwin && !cgo

package hostname

import (
	"os"
	"strings"
)

func machineName() string {
	name, _ := os.Hostname()
	return strings.TrimSuffix(name, ".local")
}
