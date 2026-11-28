//go:build windows

package main

import (
	"fmt"
	"syscall"
	"unsafe"
)

// Use the same Windows known-folder API as OpenMW. Documents may be redirected
// to another drive or OneDrive; USERPROFILE/Documents would not be equivalent.
func platformDocumentsPath() (string, error) {
	knownFolder := syscall.NewLazyDLL("shell32.dll").NewProc("SHGetKnownFolderPath")
	freeMemory := syscall.NewLazyDLL("ole32.dll").NewProc("CoTaskMemFree")
	if err := knownFolder.Find(); err != nil {
		return "", err
	}
	if err := freeMemory.Find(); err != nil {
		return "", err
	}
	documentsID := syscall.GUID{Data1: 0xFDD39AD0, Data2: 0x238F, Data3: 0x46AF, Data4: [8]byte{0xAD, 0xB4, 0x6C, 0x85, 0x48, 0x03, 0x69, 0xC7}}
	var pointer *uint16
	status, _, _ := knownFolder.Call(uintptr(unsafe.Pointer(&documentsID)), 0, 0, uintptr(unsafe.Pointer(&pointer)))
	if int32(status) < 0 || pointer == nil {
		return "", fmt.Errorf("Windows Documents known-folder lookup failed: 0x%x; specify --config PATH", status)
	}
	defer freeMemory.Call(uintptr(unsafe.Pointer(pointer)))
	return syscall.UTF16ToString(unsafe.Slice(pointer, 32768)), nil
}
