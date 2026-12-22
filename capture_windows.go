package main

import (
	"errors"
	"golang.org/x/sys/windows"
	"strings"
	"unsafe"
)

var u = windows.NewLazySystemDLL("user32.dll")
var g = windows.NewLazySystemDLL("gdi32.dll")
var foreground = u.NewProc("GetForegroundWindow")
var titleProc = u.NewProc("GetWindowTextW")
var getDC = u.NewProc("GetDC")
var releaseDC = u.NewProc("ReleaseDC")
var toScreen = u.NewProc("ClientToScreen")
var windowAt = u.NewProc("WindowFromPoint")
var createDC = g.NewProc("CreateCompatibleDC")
var deleteDC = g.NewProc("DeleteDC")
var createDIB = g.NewProc("CreateDIBSection")
var selectObject = g.NewProc("SelectObject")
var deleteObject = g.NewProc("DeleteObject")
var blit = g.NewProc("BitBlt")
var flush = g.NewProc("GdiFlush")

type capture struct{}
type point struct{ X, Y int32 }
type bitmap struct {
	Size          uint32
	Width, Height int32
	Planes, Bits  uint16
	Rest          [6]uint32
}

func newCapture() (*capture, error) { u.NewProc("SetProcessDPIAware").Call(); return &capture{}, nil }
func (*capture) close()             {}
func (*capture) grab(pt point, w, h int32) ([]byte, error) {
	fail := errors.New("Cannot read WoW. Use windowed or borderless mode")
	src, _, _ := getDC.Call(0)
	if src == 0 {
		return nil, fail
	}
	defer releaseDC.Call(0, src)
	dc, _, _ := createDC.Call(src)
	if dc == 0 {
		return nil, fail
	}
	defer deleteDC.Call(dc)
	var bits *byte
	info := bitmap{Size: 40, Width: w, Height: -h, Planes: 1, Bits: 32}
	dib, _, _ := createDIB.Call(src, uintptr(unsafe.Pointer(&info)), 0, uintptr(unsafe.Pointer(&bits)), 0, 0)
	if dib == 0 || bits == nil {
		return nil, fail
	}
	defer deleteObject.Call(dib)
	old, _, _ := selectObject.Call(dc, dib)
	defer selectObject.Call(dc, old)
	ok, _, _ := blit.Call(dc, 0, 0, uintptr(w), uintptr(h), src, uintptr(pt.X), uintptr(pt.Y), 0x00CC0020)
	if ok == 0 {
		return nil, fail
	}
	flush.Call()
	return append([]byte(nil), unsafe.Slice(bits, int(w*h*4))...), nil
}
func (s *capture) read() ([]byte, error) {
	hwnd, _, _ := foreground.Call()
	var name [150]uint16
	titleProc.Call(hwnd, uintptr(unsafe.Pointer(&name[0])), uintptr(len(name)))
	wait := errors.New("Waiting for WoW in the foreground")
	if !strings.HasPrefix(windows.UTF16ToString(name[:]), "World of Warcraft") {
		return nil, wait
	}
	var pt point
	ok, _, _ := toScreen.Call(hwnd, uintptr(unsafe.Pointer(&pt)))
	if ok == 0 {
		return nil, wait
	}
	at, _, _ := windowAt.Call(*(*uintptr)(unsafe.Pointer(&pt)))
	if at != hwnd {
		return nil, wait
	}
	b, err := s.grab(pt, 36, 3)
	if err != nil || !hasMarker(b) {
		return nil, err
	}
	return s.grab(pt, width, height)
}
