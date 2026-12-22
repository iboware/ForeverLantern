package main

import (
	"context"
	"crypto/aes"
	"crypto/cipher"
	"crypto/rand"
	"encoding/base64"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"time"

	"github.com/coreos/go-oidc/v3/oidc"
	"github.com/zalando/go-keyring"
	"golang.org/x/oauth2"
)

const issuer = "https://auth.openai.com"
const resource = "https://api.openai.com/v1"
const dynamic = "dynamic_agent_client"
const scopes = "openid profile email offline_access resource.invoke chatgpt.tokens.use.direct"

var client = &http.Client{Timeout: 75 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}

type settings struct{ Host, Client, Subject, Game, Model string }
type tokens struct {
	Access   string    `json:"access_token"`
	Refresh  string    `json:"refresh_token"`
	ID       string    `json:"id_token"`
	Scope    string    `json:"scope"`
	Lifetime int64     `json:"expires_in"`
	Expiry   time.Time `json:"-"`
}
type saved struct {
	Tokens tokens
	Until  time.Time
}
type attempt struct {
	state, nonce, verifier, redirect, registered string
	deadline                                     time.Time
}
type account struct {
	sync.Mutex
	dir     string
	cfg     settings
	pending *attempt
	tok     tokens
	memory  bool
	models  []model
}

func random() string          { return base64.RawURLEncoding.EncodeToString(makeRandom(32)) }
func makeRandom(n int) []byte { b := make([]byte, n); rand.Read(b); return b }
func (a *account) save() error {
	b, e := json.Marshal(a.cfg)
	if e != nil {
		return e
	}
	r, e := os.OpenRoot(a.dir)
	if e != nil {
		return e
	}
	defer r.Close()
	return replace(r, "settings.json", b)
}
func loadAccount(dir string) (*account, error) {
	if e := os.MkdirAll(dir, 0700); e != nil {
		return nil, e
	}
	a := &account{dir: dir}
	b, e := os.ReadFile(filepath.Join(dir, "settings.json"))
	if os.IsNotExist(e) {
		id := makeRandom(16)
		id[6] = (id[6] & 15) | 64
		id[8] = (id[8] & 63) | 128
		a.cfg.Host = fmt.Sprintf("urn:uuid:%x-%x-%x-%x-%x", id[:4], id[4:6], id[6:8], id[8:10], id[10:])
		e = a.save()
	} else if e == nil {
		e = json.Unmarshal(b, &a.cfg)
	}
	if e != nil || a.cfg.Host == "" {
		return nil, errors.New("cannot load Lantern settings")
	}
	if a.cfg.Client != "" {
		if b, e := os.ReadFile(filepath.Join(dir, "session.bin")); e == nil {
			if g, e := a.vault(false); e == nil && len(b) > g.NonceSize() {
				n := g.NonceSize()
				v, e := g.Open(nil, b[:n], b[n:], a.aad())
				var s saved
				if e == nil && json.Unmarshal(v, &s) == nil {
					a.tok = s.Tokens
					a.tok.Expiry = s.Until
				}
			}
		}
	}
	return a, nil
}
func (a *account) aad() []byte {
	return []byte(a.cfg.Host + "\x00" + a.cfg.Client + "\x00" + a.cfg.Subject)
}
func (a *account) vault(create bool) (cipher.AEAD, error) {
	v, e := keyring.Get("ForeverLantern", a.cfg.Host)
	if errors.Is(e, keyring.ErrNotFound) && create {
		v = random()
		e = keyring.Set("ForeverLantern", a.cfg.Host, v)
	}
	if e != nil {
		return nil, e
	}
	key, e := base64.RawURLEncoding.DecodeString(v)
	if e != nil {
		return nil, e
	}
	block, e := aes.NewCipher(key)
	if e != nil {
		return nil, e
	}
	return cipher.NewGCM(block)
}
func (a *account) persist(t tokens) {
	a.tok = t
	a.memory = true
	g, e := a.vault(true)
	if e != nil {
		return
	}
	buf, e := json.Marshal(saved{t, t.Expiry})
	if e != nil {
		return
	}
	n := makeRandom(g.NonceSize())
	enc := g.Seal(n, n, buf, a.aad())
	r, e := os.OpenRoot(a.dir)
	if e != nil {
		return
	}
	defer r.Close()
	a.memory = replace(r, "session.bin", enc) != nil
}
func (a *account) begin(redirect string) string {
	a.Lock()
	defer a.Unlock()
	p := &attempt{random(), random(), oauth2.GenerateVerifier(), redirect, a.cfg.Client, time.Now().Add(10 * time.Minute)}
	a.pending = p
	q := url.Values{"response_type": {"code"}, "resource": {resource}, "scope": {scopes}, "redirect_uri": {redirect},
		"code_challenge_method": {"S256"}, "code_challenge": {oauth2.S256ChallengeFromVerifier(p.verifier)},
		"nonce": {p.nonce}, "state": {p.state}, "ext_agent_host_id": {a.cfg.Host}}
	if p.registered == "" {
		q.Set("client_id", dynamic)
		q.Set("agent_name_hint", "Forever Lantern")
	} else {
		q.Set("client_id", p.registered)
	}
	return issuer + "/api/accounts/authorize?" + q.Encode()
}
func form(ctx context.Context, endpoint string, v url.Values) (*http.Response, error) {
	r, e := http.NewRequestWithContext(ctx, "POST", issuer+"/api/accounts/oauth/"+endpoint, strings.NewReader(v.Encode()))
	if e != nil {
		return nil, e
	}
	r.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	return client.Do(r)
}
func grant(ctx context.Context, v url.Values, old tokens) (tokens, error) {
	var t tokens
	v.Set("resource", resource)
	res, e := form(ctx, "token", v)
	if e != nil {
		return t, errors.New("ChatGPT sign-in network error")
	}
	defer res.Body.Close()
	if res.StatusCode != 200 || json.NewDecoder(io.LimitReader(res.Body, 128<<10)).Decode(&t) != nil || t.Access == "" || t.Lifetime <= 0 {
		return tokens{}, errors.New("ChatGPT authorization expired. Please reconnect")
	}
	if t.Refresh == "" {
		t.Refresh = old.Refresh
	}
	if t.Scope == "" {
		t.Scope = old.Scope
	}
	if t.ID == "" {
		t.ID = old.ID
	}
	if !strings.Contains(" "+t.Scope+" ", " chatgpt.tokens.use.direct ") {
		return tokens{}, errors.New("ChatGPT plan usage permission is required")
	}
	t.Expiry = time.Now().Add(time.Duration(t.Lifetime) * time.Second)
	return t, nil
}
func (a *account) finish(ctx context.Context, q url.Values) error {
	a.Lock()
	defer a.Unlock()
	p := a.pending
	if p == nil || p.state != q.Get("state") || time.Now().After(p.deadline) {
		return errors.New("invalid or expired sign-in attempt")
	}
	a.pending = nil
	id := q.Get("client_id")
	if id == "" {
		id = p.registered
	}
	if q.Get("error") != "" || q.Get("code") == "" || id == "" || id == dynamic || (p.registered != "" && p.registered != id) {
		return errors.New("sign-in cancelled or registration incomplete")
	}
	t, e := grant(ctx, url.Values{"client_id": {id}, "grant_type": {"authorization_code"}, "code": {q.Get("code")}, "redirect_uri": {p.redirect}, "code_verifier": {p.verifier}}, tokens{})
	if e != nil {
		return e
	}
	keys := oidc.NewRemoteKeySet(oidc.ClientContext(context.Background(), client), issuer+"/.well-known/jwks.json")
	tok, e := oidc.NewVerifier(issuer, keys, &oidc.Config{ClientID: id, SupportedSigningAlgs: []string{"RS256", "ES256"}}).Verify(ctx, t.ID)
	if e != nil || tok.Nonce != p.nonce || tok.Subject == "" || (a.cfg.Subject != "" && a.cfg.Subject != tok.Subject) {
		return errors.New("ChatGPT account could not be verified")
	}
	prev := a.cfg
	a.cfg.Client = id
	a.cfg.Subject = tok.Subject
	if e = a.save(); e != nil {
		a.cfg = prev
		return errors.New("cannot save registration")
	}
	a.persist(t)
	return nil
}
func (a *account) access(ctx context.Context) (string, string, error) {
	a.Lock()
	defer a.Unlock()
	if a.tok.Access == "" {
		return "", "", errors.New("Open Forever Lantern on the desktop and choose Continue with ChatGPT")
	}
	if time.Until(a.tok.Expiry) < time.Minute {
		if a.tok.Refresh == "" {
			return "", "", errors.New("Reconnect ChatGPT in Lantern")
		}
		t, e := grant(ctx, url.Values{"client_id": {a.cfg.Client}, "grant_type": {"refresh_token"}, "refresh_token": {a.tok.Refresh}}, a.tok)
		if e != nil {
			return "", "", e
		}
		a.persist(t)
	}
	return a.tok.Access, a.cfg.Model, nil
}
func (a *account) disconnect(ctx context.Context) error {
	a.Lock()
	defer a.Unlock()
	a.pending = nil
	if a.tok.Refresh != "" {
		res, e := form(ctx, "revoke", url.Values{"token": {a.tok.Refresh}, "token_type_hint": {"refresh_token"}, "client_id": {a.cfg.Client}})
		if e != nil {
			return errors.New("cannot revoke session. Retry or disconnect via ChatGPT settings")
		}
		res.Body.Close()
		if res.StatusCode != 200 {
			return errors.New("revocation not confirmed. Check ChatGPT settings")
		}
	}
	a.tok = tokens{}
	a.models = nil
	a.cfg.Model = ""
	a.memory = false
	os.Remove(filepath.Join(a.dir, "session.bin"))
	_ = keyring.Delete("ForeverLantern", a.cfg.Host)
	// Keep the non-secret registration for reconnecting the same account.
	return a.save()
}
