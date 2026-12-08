//go:build darwin && cgo

package hostname

/*
#cgo LDFLAGS: -framework SystemConfiguration -framework CoreFoundation
#include <SystemConfiguration/SystemConfiguration.h>
*/
import "C"

import (
	"os"
	"strings"
)

func machineName() string {
	if name := computerName(); name != "" {
		return name
	}
	name, _ := os.Hostname()
	return strings.TrimSuffix(name, ".local")
}

func computerName() string {
	name := C.SCDynamicStoreCopyComputerName(0, nil)
	if name == 0 {
		return ""
	}
	defer C.CFRelease(C.CFTypeRef(name))

	length := C.CFStringGetLength(name)
	if length == 0 {
		return ""
	}
	const encoding = C.kCFStringEncodingUTF8
	maxBytes := C.CFStringGetMaximumSizeForEncoding(length, encoding)
	if maxBytes <= 0 {
		return ""
	}
	data := make([]byte, maxBytes)
	var used C.CFIndex
	converted := C.CFStringGetBytes(name, C.CFRangeMake(0, length), encoding, 0, 0, (*C.UInt8)(&data[0]), maxBytes, &used)
	if converted != length {
		return ""
	}
	return string(data[:used])
}
