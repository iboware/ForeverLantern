package main

import (
	"context"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"time"
)

type monitor struct {
	sync.Mutex
	state, last, dir string
	paused           bool
}

func (m *monitor) update(s string, action bool) {
	m.Lock()
	defer m.Unlock()
	if action {
		m.last = s
	} else {
		m.state = s
	}
}
func (m *monitor) folder(dir string) { m.Lock(); m.dir = dir; m.Unlock() }
func (m *monitor) status() (string, string, string, bool) {
	m.Lock()
	defer m.Unlock()
	return m.state, m.last, m.dir, m.paused
}

func installed(dir string) bool {
	r, e := addons(dir)
	if e != nil {
		return false
	}
	defer r.Close()
	main, err := r.ReadFile("ForeverLantern/ForeverLantern.toc")
	if err != nil || !strings.Contains(string(main), "## Author: Forever Lantern contributors") {
		return false
	}
	_, err = r.Stat(slotName(slots) + "/Reply.lua")
	return err == nil
}
func autoFolder(a *account) string {
	if installed(a.cfg.Game) {
		return a.cfg.Game
	}
	if runtime.GOOS == "linux" {
		h, _ := os.UserHomeDir()
		d := filepath.Join(h, "Games", "wow-forever", "World of Warcraft", "_forever_")
		if installed(d) {
			return d
		}
	}
	return ""
}

type result struct{ id, text string }

func (m *monitor) run(ctx context.Context, a *account) {
	var c *capture
	var dir string
	var root *os.Root
	var prev packet
	var data []byte
	var sent int
	var last time.Time
	var cancel context.CancelFunc
	done := make(chan result, 2)
	seen := map[string]time.Time{}
	clear := func() {
		if sent != 0 && root != nil {
			_ = writeSlot(root, sent, []byte(emptyReply))
		}
		sent = 0
	}
	reset := func() {
		if cancel != nil {
			cancel()
			cancel = nil
		}
		clear()
		prev = packet{}
		data = nil
	}
	defer func() {
		reset()
		if c != nil {
			c.close()
		}
		if root != nil {
			root.Close()
		}
	}()
	tick := time.NewTicker(220 * time.Millisecond)
	defer tick.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case v := <-done:
			if v.id == prev.ID {
				data = replyData(v.id, v.text)
				m.update("Answer ready", true)
			}
			continue
		case <-tick.C:
		}
		_, _, d, paused := m.status()
		if paused || d == "" {
			reset()
			if paused {
				m.update("Link paused", false)
			} else {
				m.update("Choose a Forever installation", false)
			}
			continue
		}
		if d != dir {
			reset()
			if root != nil {
				root.Close()
			}
			var e error
			root, e = addons(d)
			if e != nil {
				m.update("Check your game path", false)
				dir = ""
				continue
			}
			dir = d
		}
		if c == nil {
			var e error
			c, e = newCapture()
			if e != nil {
				m.update("Waiting for display access", false)
				continue
			}
		}
		if prev.ID != "" && time.Since(last) > 25*time.Second {
			reset()
		}
		b, e := c.read()
		if e != nil {
			m.update(e.Error(), false)
			continue
		}
		m.update("WoW detected", false)
		if b == nil {
			continue
		}
		p, ok := decode(b)
		if !ok {
			m.update("Signal incomplete. Check your UI scale or HDR.", true)
			continue
		}
		if prev.ID != p.ID {
			if _, known := seen[p.ID]; known {
				continue
			}
			for k, v := range seen {
				if time.Since(v) > 10*time.Minute {
					delete(seen, k)
				}
			}
			reset()
			seen[p.ID] = time.Now()
			prev = p
			if p.Question == "LANTERN_PING" && p.Context == "" {
				data = replyData(p.ID, "Connected. Lantern received your test and sent this reply locally. No ChatGPT request was made.")
				m.update("Offline test received", true)
			} else {
				m.update("Question received", true)
				req, stop := context.WithTimeout(ctx, 75*time.Second)
				cancel = stop
				go func(q packet) {
					msg, err := a.answer(req, q)
					if err != nil {
						msg = err.Error()
					}
					select {
					case done <- result{q.ID, msg}:
					case <-ctx.Done():
					}
				}(p)
			}
		}
		if p.Context != prev.Context || p.Question != prev.Question || p.Slot < prev.Slot {
			continue
		}
		last = time.Now()
		prev.Slot = p.Slot
		if data != nil && p.Slot != sent {
			clear()
			if writeSlot(root, p.Slot, data) != nil {
				m.update("Cannot update the reply module. Reinstall Lantern.", true)
				continue
			}
			sent = p.Slot
			if p.Question == "LANTERN_PING" {
				m.update("Test reply written", true)
			} else {
				m.update("Reply written", true)
			}
		}
	}
}
