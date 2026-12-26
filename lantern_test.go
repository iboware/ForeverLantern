package main

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"

	"github.com/go-jose/go-jose/v4"
	"github.com/go-jose/go-jose/v4/jwt"
	"github.com/zalando/go-keyring"
)

func TestRoundTrip(t *testing.T) {
	if _, e := exec.LookPath("luajit"); e != nil {
		t.Skip("install luajit to exercise the addon")
	}
	path := filepath.Join(t.TempDir(), "cells")
	out, e := exec.Command("luajit", "tests/guide.lua", path).CombinedOutput()
	if e != nil {
		t.Fatalf("%v %s", e, out)
	}
	b, _ := os.ReadFile(path)
	p, ok := decode(b)
	if !ok || p.Question != "LANTERN_PING" || p.Context != "" || p.Slot != 1 || !hasMarker(append(append(append([]byte{}, b[:144]...), b[1152:1152+144]...), b[2304:2304+144]...)) {
		t.Fatal("Lua test frame failed")
	}
	b[(width+105)*4] ^= 255
	if _, ok = decode(b); ok {
		t.Fatal("corrupt checksum accepted")
	}
	b, _ = os.ReadFile(path + ".max")
	full, valid := decode(b)
	if !valid || len(full.Question) != 440 || len(full.Context) < 640 {
		t.Fatal("maximum size card failed")
	}
	b, _ = os.ReadFile(path + ".ask")
	p, ok = decode(b)
	if !ok || !strings.Contains(p.Question, "Çığ") || !strings.Contains(p.Context, "Hunter") || p.Slot != 2 {
		t.Fatal("UTF-8/context lost")
	}
	// Distinct per-channel shifts and small quantization differences in a
	// captured frame must preserve the message. Reject a flat dark background.
	adjusted := append([]byte(nil), b...)
	for i, v := range adjusted {
		if i%4 == 3 {
			continue
		}
		adjusted[i] = byte(24 + (int(v)*3)/2 + i%3 + i%4)
	}
	if got, ok := decode(adjusted); !ok || got != p {
		t.Fatal("calibrated card lost data")
	}
	for i := range adjusted {
		adjusted[i] = 20
	}
	if _, ok := decode(adjusted); ok || hasMarker(adjusted[:36*3*4]) {
		t.Fatal("blank frame detected")
	}
	answer := "\\\");error('model ran') --\n|cffff0000ü"
	file := path + ".lua"
	if e = os.WriteFile(file, replyData(p.ID, answer), 0600); e != nil {
		t.Fatal(e)
	}
	cmd := exec.Command("luajit", "-e", `function ForeverLanternReceive(id,s) io.write(s) end; dofile(os.getenv("REPLY"))`)
	cmd.Env = append(os.Environ(), "REPLY="+file)
	s, e := cmd.CombinedOutput()
	if e != nil || string(s) != answer {
		t.Fatal("answer was executable or mutated", e)
	}
}
func TestInstall(t *testing.T) {
	home, _ := os.UserHomeDir()
	tmp, e := os.MkdirTemp(home, ".lantern-test-")
	if e != nil {
		t.Fatal(e)
	}
	defer os.RemoveAll(tmp)
	t.Setenv("HOME", tmp)
	game := filepath.Join(tmp, "_forever_")
	dir := filepath.Join(game, "Interface", "AddOns")
	os.MkdirAll(dir, 0700)
	os.WriteFile(filepath.Join(game, "Wow.exe"), nil, 0600)
	os.WriteFile(filepath.Join(dir, "other"), []byte("untouched"), 0600)
	if e = install(filepath.Join(tmp, "_retail_")); e == nil {
		t.Fatal("accepted Retail")
	}
	if e = install(game); e != nil {
		t.Fatal(e)
	}
	for _, name := range []string{"ForeverLantern", slotName(1), slotName(slots)} {
		toc, err := os.ReadFile(filepath.Join(dir, name, name+".toc"))
		if err != nil || !strings.HasPrefix(string(toc), "## Interface: 16001, 16002\n") {
			t.Fatalf("missing Forever interface versions in %s", name)
		}
	}
	if _, err := os.Stat(filepath.Join(dir, "ForeverLantern", "Theme.lua")); err != nil {
		t.Fatal(err)
	}
	if !installed(game) {
		t.Fatal("not recognized")
	}
	if e = install(game); e != nil {
		t.Fatal(e)
	}
	b, _ := os.ReadFile(filepath.Join(dir, "other"))
	if string(b) != "untouched" {
		t.Fatal("modified unrelated file")
	}
	os.WriteFile(filepath.Join(dir, "ForeverLantern", "ForeverLantern.toc"), []byte("foreign"), 0600)
	if e = install(game); e == nil {
		t.Fatal("overwrote a foreign addon")
	}
}
func TestStream(t *testing.T) {
	for _, s := range []string{"", "data: [DONE]\n", "data: {\"type\":\"response.incomplete\"}\n", "data: {\"type\":\"response.failed\"}\n", "data: {\"type\":\"response.output_text.delta\",\"delta\":\"partial\"}\n"} {
		if _, e := readStream(strings.NewReader(s)); e == nil {
			t.Fatal("accepted unfinished answer")
		}
	}
}

type roundTrip func(*http.Request) (*http.Response, error)

func (f roundTrip) RoundTrip(r *http.Request) (*http.Response, error) { return f(r) }
func TestChatGPT(t *testing.T) {
	keyring.MockInit()
	before := client
	defer func() { client = before }()
	a, e := loadAccount(t.TempDir())
	if e != nil {
		t.Fatal(e)
	}
	start, _ := url.Parse(a.begin(origin + "/auth/callback"))
	q := start.Query()
	if q.Get("client_id") != dynamic || q.Get("code_challenge") == "" || !strings.HasPrefix(q.Get("ext_agent_host_id"), "urn:uuid:") {
		t.Fatal("registration")
	}
	if a.finish(t.Context(), url.Values{"state": {"other"}}) == nil {
		t.Fatal("accepted mismatched state")
	}
	key, e := rsa.GenerateKey(rand.Reader, 2048)
	if e != nil {
		t.Fatal(e)
	}
	sign, e := jose.NewSigner(jose.SigningKey{Algorithm: jose.RS256, Key: key}, (&jose.SignerOptions{}).WithHeader("kid", "demo"))
	if e != nil {
		t.Fatal(e)
	}
	id, e := jwt.Signed(sign).Claims(map[string]any{"iss": issuer, "aud": "example", "exp": time.Now().Unix() + 1200, "sub": "mock", "nonce": q.Get("nonce")}).Serialize()
	if e != nil {
		t.Fatal(e)
	}
	jwks, _ := json.Marshal(jose.JSONWebKeySet{Keys: []jose.JSONWebKey{{Key: &key.PublicKey, KeyID: "demo", Algorithm: "RS256", Use: "sig"}}})
	client = &http.Client{Transport: roundTrip(func(r *http.Request) (*http.Response, error) {
		var data string
		switch r.URL.Path {
		case "/.well-known/jwks.json":
			data = string(jwks)
		case "/api/accounts/oauth/token":
			r.ParseForm()
			if r.Form.Get("client_id") != "example" || r.Form.Get("resource") != resource {
				t.Error("wrong credential request")
			}
			b, _ := json.Marshal(tokens{Access: "test-token", Refresh: "rotation", Lifetime: 3600, Scope: scopes, ID: id})
			data = string(b)
		case "/v1/models":
			data = `{"models":[{"slug":"hidden"},{"slug":"sample","visibility":"list","display_name":"Sample"}]}`
		case "/v1/responses":
			var payload map[string]any
			json.NewDecoder(r.Body).Decode(&payload)
			if payload["store"] != false || payload["stream"] != true || payload["model"] != "sample" || r.Header.Get("Authorization") != "Bearer test-token" {
				t.Error("bad request")
			}
			data = "data: {\"type\":\"response.output_text.delta\",\"delta\":\"Walk east\"}\n\ndata: {\"type\":\"response.completed\"}\n\n"
		case "/api/accounts/oauth/revoke":
		default:
			t.Errorf("unexpected call %s", r.URL.Path)
		}
		return &http.Response{StatusCode: 200, Body: io.NopCloser(strings.NewReader(data)), Header: http.Header{"Content-Type": {"application/json"}}}, nil
	})}
	ctx := context.Background()
	if e = a.finish(ctx, url.Values{"client_id": {"example"}, "code": {"demo"}, "state": {q.Get("state")}}); e != nil {
		t.Fatal(e)
	}
	if e = a.catalog(ctx); e != nil {
		t.Fatal(e)
	}
	b, e := loadAccount(a.dir)
	if e != nil || b.tok.Access != "test-token" {
		t.Fatal("keyring restore", e)
	}
	b.tok.Expiry = time.Now()
	msg, e := b.answer(ctx, packet{Question: "Where?"})
	if e != nil || msg != "Walk east" {
		t.Fatal("inference", e)
	}
	if e = b.disconnect(ctx); e != nil {
		t.Fatal(e)
	}
	if _, _, e = b.access(ctx); e == nil {
		t.Fatal("tokens remain after disconnect")
	}
}
func TestLoopback(t *testing.T) {
	a, e := loadAccount(t.TempDir())
	if e != nil {
		t.Fatal(e)
	}
	p := &panel{a, &monitor{}, random(), func() { t.Error("unauthorized shutdown") }}
	for _, h := range []string{origin, "http://example.org"} {
		r := httptest.NewRequest("POST", h+"/quit", nil)
		w := httptest.NewRecorder()
		p.ServeHTTP(w, r)
		if w.Code != 403 {
			t.Fatal("bad origin/token accepted")
		}
	}
}

func TestLoginFormOrigin(t *testing.T) {
	a, err := loadAccount(t.TempDir())
	if err != nil {
		t.Fatal(err)
	}
	p := &panel{a, &monitor{}, random(), func() {}}
	panelPage := httptest.NewRecorder()
	p.ServeHTTP(panelPage, httptest.NewRequest("GET", origin+"/", nil))
	if panelPage.Header().Get("Referrer-Policy") != "same-origin" {
		t.Fatal("form needs a same-origin referrer policy")
	}
	for _, source := range []string{"null", "https://example.org", origin} {
		r := httptest.NewRequest("POST", origin+"/login", strings.NewReader(url.Values{"key": {p.key}}.Encode()))
		r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
		r.Header.Set("Origin", source)
		w := httptest.NewRecorder()
		p.ServeHTTP(w, r)
		if source != origin {
			if w.Code != 403 {
				t.Fatal("accepted foreign login form")
			}
		} else if w.Code != 303 || !strings.HasPrefix(w.Header().Get("Location"), issuer+"/api/accounts/authorize?") {
			t.Fatal("login redirect failed")
		}
	}
}
