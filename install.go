package main

import (
	"embed"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"unicode/utf8"
)

//go:embed addon/*
var bundle embed.FS

const emptyReply = "-- Forever Lantern reply. No pending result.\n"

func slotName(i int) string { return fmt.Sprintf("ForeverLantern_R%03d", i) }
func addons(dir string) (*os.Root, error) {
	if !filepath.IsAbs(dir) || !strings.EqualFold(filepath.Base(filepath.Clean(dir)), "_forever_") {
		return nil, errors.New("select the absolute _forever_ folder")
	}
	if runtime.GOOS == "linux" {
		home, _ := os.UserHomeDir()
		real, err := filepath.EvalSymlinks(filepath.Join(dir, "Interface", "AddOns"))
		if err != nil || !strings.HasPrefix(real, home+string(os.PathSeparator)) {
			return nil, errors.New("Linux writes are limited to AddOns inside your home directory")
		}
	}
	for _, part := range []string{"", "Interface", "Interface/AddOns"} {
		st, e := os.Lstat(filepath.Join(dir, part))
		if e != nil || !st.IsDir() || st.Mode()&os.ModeSymlink != 0 {
			return nil, errors.New("need a real _forever_/Interface/AddOns folder")
		}
	}
	if st, e := os.Stat(filepath.Join(dir, "Wow.exe")); e != nil || !st.Mode().IsRegular() {
		return nil, errors.New("Wow.exe missing from _forever_")
	}
	return os.OpenRoot(filepath.Join(dir, "Interface", "AddOns"))
}
func replace(root *os.Root, name string, b []byte) error {
	path := name + "." + random() + ".lantern-tmp"
	f, err := root.OpenFile(path, os.O_CREATE|os.O_WRONLY|os.O_EXCL, 0600)
	if err != nil {
		return err
	}
	defer root.Remove(path)
	_, err = f.Write(b)
	e := f.Close()
	if err != nil {
		return err
	}
	if e != nil {
		return e
	}
	return root.Rename(path, name)
}
func install(dir string) error {
	r, e := addons(dir)
	if e != nil {
		return e
	}
	defer r.Close()
	// Reject collisions before making changes.
	for i := 0; i <= slots; i++ {
		d := slotName(i)
		if i == 0 {
			d = "ForeverLantern"
		}
		st, err := r.Lstat(d)
		if os.IsNotExist(err) {
			continue
		}
		if err != nil || !st.IsDir() {
			return fmt.Errorf("unexpected path %s", d)
		}
		b, err := r.ReadFile(d + "/" + d + ".toc")
		if err != nil || !strings.Contains(string(b), "## Author: Forever Lantern contributors") {
			return fmt.Errorf("another addon owns %s", d)
		}
	}
	for i := 1; i <= slots; i++ {
		d := slotName(i)
		if e = r.MkdirAll(d, 0700); e != nil {
			return e
		}
		toc := fmt.Sprintf("## Interface: 16001, 16002\n## Title: Lantern · Reply %03d\n## Author: Forever Lantern contributors\n## Dependencies: ForeverLantern\n## LoadOnDemand: 1\n## Group: ForeverLantern\n## Category: Forever Lantern\nReply.lua\n", i)
		if e = replace(r, d+"/"+d+".toc", []byte(toc)); e != nil {
			return e
		}
		if e = replace(r, d+"/Reply.lua", []byte(emptyReply)); e != nil {
			return e
		}
	}
	if e = r.MkdirAll("ForeverLantern", 0700); e != nil {
		return e
	}
	files, e := bundle.ReadDir("addon")
	if e != nil {
		return e
	}
	for _, f := range files {
		b, err := bundle.ReadFile("addon/" + f.Name())
		if err != nil {
			return err
		}
		if e = replace(r, "ForeverLantern/"+f.Name(), b); e != nil {
			return e
		}
	}
	return nil
}
func replyData(id, text string) []byte {
	if !validID.MatchString(id) {
		return nil
	}
	text = strings.ToValidUTF8(text, "?")
	if len(text) > 4000 {
		n := 4000
		for n > 0 && !utf8.RuneStart(text[n]) {
			n--
		}
		text = text[:n] + "…"
	}
	var b strings.Builder
	fmt.Fprintf(&b, "-- Forever Lantern reply\nForeverLanternReceive(\"%s\",\"", id)
	// Never insert model text as Lua source, even inside long brackets.
	for _, c := range []byte(text) {
		fmt.Fprintf(&b, "\\%03d", c)
	}
	b.WriteString("\")\n")
	return []byte(b.String())
}
func writeSlot(r *os.Root, i int, data []byte) error {
	if i < 1 || i > slots || len(data) == 0 {
		return errors.New("bad reply slot")
	}
	name := slotName(i)
	st, e := r.Lstat(name)
	if e != nil || !st.IsDir() {
		return errors.New("reply module not installed")
	}
	return replace(r, name+"/Reply.lua", data)
}
