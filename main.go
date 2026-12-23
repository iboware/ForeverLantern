package main

import (
	"context"
	_ "embed"
	"encoding/json"
	"flag"
	"fmt"
	"html/template"
	"log"
	"net"
	"net/http"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

//go:embed panel.html
var html string
var page = template.Must(template.New("panel").Parse(html))

const address = "127.0.0.1:23471"
const origin = "http://" + address

type panel struct {
	*account
	link *monitor
	key  string
	stop context.CancelFunc
}

func (p *panel) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Cache-Control", "no-store")
	w.Header().Set("Referrer-Policy", "no-referrer")
	w.Header().Set("X-Content-Type-Options", "nosniff")
	w.Header().Set("Content-Security-Policy", "default-src 'none'; script-src 'nonce-"+p.key+"'; style-src 'unsafe-inline'; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'self' https://auth.openai.com")
	if r.Host != address {
		http.Error(w, "invalid host", 403)
		return
	}
	ctx, cancel := context.WithTimeout(r.Context(), 30*time.Second)
	defer cancel()
	if r.Method == "GET" {
		switch r.URL.Path {
		case "/":
			// A no-referrer document can turn the login form's POST Origin
			// into "null". Keep the origin check and omit cross-site referrers.
			w.Header().Set("Referrer-Policy", "same-origin")
			w.Header().Set("Content-Type", "text/html; charset=utf-8")
			_ = page.Execute(w, p.key)
		case "/auth/callback":
			if e := p.finish(ctx, r.URL.Query()); e != nil {
				http.Error(w, e.Error()+". Return to Lantern and try again.", 400)
				return
			}
			if e := p.catalog(ctx); e != nil {
				p.link.update(e.Error(), true)
			}
			http.Redirect(w, r, "/", http.StatusSeeOther)
		default:
			http.NotFound(w, r)
		}
		return
	}
	r.Body = http.MaxBytesReader(w, r.Body, 8192)
	if r.Method != "POST" || r.Header.Get("Origin") != origin || r.PostFormValue("key") != p.key {
		http.Error(w, "forbidden", 403)
		return
	}
	var e error
	switch r.URL.Path {
	case "/status":
		status, last, dir, paused := p.link.status()
		p.Lock()
		defer p.Unlock()
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]any{"folder": dir, "state": status, "last": last, "paused": paused,
			"connected": p.tok.Access != "", "session": p.memory, "model": p.cfg.Model, "models": p.models, "registered": p.cfg.Client != ""})
		return
	case "/install":
		dir := strings.Trim(strings.TrimSpace(r.PostFormValue("folder")), "\"")
		dir = filepath.Clean(dir)
		if e = install(dir); e == nil {
			p.Lock()
			p.cfg.Game = dir
			e = p.save()
			p.Unlock()
			p.link.folder(dir)
			p.link.update("Installed. Restart WoW to load Lantern.", true)
		}
	case "/login":
		http.Redirect(w, r, p.begin(origin+"/auth/callback"), http.StatusSeeOther)
		return
	case "/logout":
		e = p.disconnect(ctx)
	case "/forget":
		p.Lock()
		if p.tok.Access == "" {
			p.pending = nil
			p.cfg.Client = ""
			p.cfg.Subject = ""
			p.cfg.Model = ""
			e = p.save()
		}
		p.Unlock()
	case "/models":
		e = p.catalog(ctx)
	case "/model":
		p.Lock()
		for _, m := range p.models {
			if m.Slug == r.PostFormValue("model") {
				p.cfg.Model = m.Slug
				e = p.save()
				break
			}
		}
		p.Unlock()
	case "/pause":
		p.link.Lock()
		p.link.paused = !p.link.paused
		p.link.Unlock()
	case "/quit":
		defer p.stop()
	default:
		http.NotFound(w, r)
		return
	}
	if e != nil {
		http.Error(w, e.Error(), 400)
		return
	}
	fmt.Fprintln(w, "ok")
}
func browse() {
	var cmd *exec.Cmd
	if runtime.GOOS == "windows" {
		cmd = exec.Command("rundll32.exe", "url.dll,FileProtocolHandler", origin)
	} else {
		cmd = exec.Command("xdg-open", origin)
	}
	if cmd.Start() == nil {
		go cmd.Wait()
	}
}
func main() {
	dir := flag.String("install", "", "install the addon into an explicit _forever_ folder and exit")
	nogui := flag.Bool("no-browser", false, "do not open the control panel")
	flag.Parse()
	if *dir != "" {
		if err := install(*dir); err != nil {
			log.Fatal(err)
		}
		fmt.Println("Installed. Restart WoW, then type /lantern show.")
		return
	}
	ln, err := net.Listen("tcp4", address)
	if err != nil {
		if !*nogui {
			browse()
		}
		fmt.Println("Lantern already running or port busy:", origin)
		return
	}
	defer ln.Close()
	cfg, e := os.UserConfigDir()
	if e != nil {
		log.Fatal(e)
	}
	a, e := loadAccount(filepath.Join(cfg, "ForeverLantern"))
	if e != nil {
		log.Fatal(e)
	}
	ctx, cancel := signal.NotifyContext(context.Background(), os.Interrupt)
	defer cancel()
	m := &monitor{dir: autoFolder(a), paused: true}
	p := &panel{a, m, random(), cancel}
	srv := &http.Server{Handler: p, ReadHeaderTimeout: 4 * time.Second, ReadTimeout: 12 * time.Second, WriteTimeout: 40 * time.Second, IdleTimeout: 30 * time.Second, MaxHeaderBytes: 32768}
	stopped := make(chan bool)
	go func() { m.run(ctx, a); close(stopped) }()
	go func() {
		if e := srv.Serve(ln); e != http.ErrServerClosed {
			cancel()
		}
	}()
	fmt.Println("Forever Lantern", origin)
	if !*nogui {
		browse()
	}
	<-ctx.Done()
	finish, end := context.WithTimeout(context.Background(), 3*time.Second)
	defer end()
	srv.Shutdown(finish)
	select {
	case <-stopped:
	case <-finish.Done():
	}
}
