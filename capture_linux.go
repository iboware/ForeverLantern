package main

import (
	"errors"
	"github.com/jezek/xgb"
	x "github.com/jezek/xgb/xproto"
	"strings"
)

type capture struct {
	c    *xgb.Conn
	win  x.Window
	list x.Atom
}

func newCapture() (*capture, error) {
	c, e := xgb.NewConn()
	if e != nil {
		return nil, e
	}
	a, e := x.InternAtom(c, false, 16, "_NET_CLIENT_LIST").Reply()
	if e != nil {
		c.Close()
		return nil, e
	}
	return &capture{c: c, list: a.Atom}, nil
}
func (s *capture) close() { s.c.Close() }
func (s *capture) match(w x.Window) bool {
	r, e := x.GetProperty(s.c, false, w, x.AtomWmClass, x.AtomString, 0, 96).Reply()
	if e != nil || r == nil {
		return false
	}
	for _, v := range strings.Split(strings.ToLower(string(r.Value)), "\x00") {
		if v == "wow.exe" || v == "wowb.exe" {
			name, err := x.GetProperty(s.c, false, w, x.AtomWmName, x.AtomAny, 0, 96).Reply()
			return err == nil && name != nil && strings.HasPrefix(string(name.Value), "World of Warcraft")
		}
	}
	return false
}
func (s *capture) find() bool {
	root := x.Setup(s.c).DefaultScreen(s.c).Root
	if r, e := x.GetProperty(s.c, false, root, s.list, x.AtomWindow, 0, 4096).Reply(); e == nil && r != nil {
		for i := 0; i+4 <= len(r.Value); i += 4 {
			w := x.Window(xgb.Get32(r.Value[i:]))
			if s.match(w) {
				s.win = w
				return true
			}
		}
	}
	if r, e := x.QueryTree(s.c, root).Reply(); e == nil && r != nil {
		for _, w := range r.Children {
			if s.match(w) {
				s.win = w
				return true
			}
		}
	}
	return false
}
func (s *capture) grab(w, h uint16) ([]byte, error) {
	r, e := x.GetImage(s.c, x.ImageFormatZPixmap, x.Drawable(s.win), 0, 0, w, h, ^uint32(0)).Reply()
	if e != nil || r == nil || len(r.Data) < 4*int(w)*int(h) {
		s.win = 0
		return nil, errors.New("Waiting for a visible WoW window")
	}
	if r.Depth == 30 {
		for i := 0; i < len(r.Data); i += 4 {
			v := xgb.Get32(r.Data[i:])
			r.Data[i] = byte(v >> 2)
			r.Data[i+1] = byte(v >> 12)
			r.Data[i+2] = byte(v >> 22)
		}
	}
	return r.Data, nil
}
func (s *capture) read() ([]byte, error) {
	if (s.win == 0 || !s.match(s.win)) && !s.find() {
		return nil, errors.New("Waiting for WoW on X11 / XWayland")
	}
	b, e := s.grab(36, 3)
	if e != nil || !hasMarker(b) {
		return nil, e
	}
	return s.grab(width, height)
}
