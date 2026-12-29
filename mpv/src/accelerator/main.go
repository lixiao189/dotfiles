package main

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/url"
	"os"
	"strconv"
	"strings"
	"sync/atomic"
	"time"
)

const chunk = 4 << 20

type proxy struct {
	URL, UA, Dir  string
	N             int
	Headers       []string
	clients       chan *http.Client
	size          int64
	mime, etag    string
	active, total atomic.Int64
	slots         chan struct{}
}

func (p *proxy) fetch(ctx context.Context, a, b int64) ([]byte, error) {
	ctx, cancel := context.WithTimeout(ctx, 45*time.Second)
	defer cancel()
	req, e := http.NewRequestWithContext(ctx, "GET", p.URL, nil)
	if e != nil {
		return nil, e
	}
	for _, s := range p.Headers {
		k, v, ok := strings.Cut(s, ":")
		if ok {
			req.Header.Set(strings.TrimSpace(k), strings.TrimSpace(v))
		}
	}
	req.Header.Set("User-Agent", p.UA)
	req.Header.Set("Accept-Encoding", "identity")
	req.Header.Set("Range", fmt.Sprintf("bytes=%d-%d", a, b))
	p.active.Add(1)
	defer p.active.Add(-1)
	var client *http.Client
	select {
	case client = <-p.clients:
	case <-ctx.Done():
		return nil, ctx.Err()
	}
	defer func() { p.clients <- client }()
	res, e := client.Do(req)
	if e != nil {
		return nil, e
	}
	defer res.Body.Close()
	var x, y, size int64
	_, e = fmt.Sscanf(res.Header.Get("Content-Range"), "bytes %d-%d/%d", &x, &y, &size)
	if e != nil || res.StatusCode != 206 || x != a || y != b || size <= b || (p.size != 0 && size != p.size) {
		return nil, fmt.Errorf("invalid range")
	}
	if p.size == 0 {
		p.size = size
		p.mime = res.Header.Get("Content-Type")
		p.etag = res.Header.Get("ETag")
	} else if p.etag != "" && res.Header.Get("ETag") != p.etag {
		return nil, fmt.Errorf("changed")
	}
	data := make([]byte, b-a+1)
	_, e = io.ReadFull(res.Body, data)
	if e != nil {
		return nil, e
	}
	p.total.Add(int64(len(data)))
	return data, nil
}

func bounds(s string, size int64) (int64, int64, bool) {
	if s == "" {
		return 0, size - 1, true
	}
	l, r, ok := strings.Cut(strings.TrimPrefix(s, "bytes="), "-")
	if !ok || !strings.HasPrefix(s, "bytes=") {
		return 0, 0, false
	}
	a, e := strconv.ParseInt(l, 10, 64)
	b := size - 1
	if l == "" {
		n, err := strconv.ParseInt(r, 10, 64)
		return max(0, size-n), b, err == nil && n > 0
	}
	if r != "" {
		v, err := strconv.ParseInt(r, 10, 64)
		if err != nil {
			return 0, 0, false
		}
		b = min(v, b)
	}
	return a, b, e == nil && a >= 0 && a <= b
}

func (p *proxy) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	if r.Method != "GET" && r.Method != "HEAD" {
		w.WriteHeader(405)
		return
	}
	s := r.Header.Get("Range")
	a, b, ok := bounds(s, p.size)
	h := w.Header()
	h.Set("Accept-Ranges", "bytes")
	if !ok {
		h.Set("Content-Range", fmt.Sprintf("bytes */%d", p.size))
		w.WriteHeader(416)
		return
	}
	h.Set("Content-Type", p.mime)
	h.Set("Content-Length", fmt.Sprint(b-a+1))
	if s != "" {
		h.Set("Content-Range", fmt.Sprintf("bytes %d-%d/%d", a, b, p.size))
		w.WriteHeader(206)
	}
	if r.Method == "HEAD" {
		return
	}
	ctx, cancel := context.WithCancel(r.Context())
	defer cancel()
	// Each queued result owns one slot until written or discarded.
	queue := []chan []byte{}
	defer func() {
		cancel()
		for _, ch := range queue {
			<-ch
			<-p.slots
		}
	}()
	for a <= b || len(queue) > 0 {
		for a <= b && len(queue) < p.N {
			if len(queue) == 0 {
				select {
				case p.slots <- struct{}{}:
				case <-ctx.Done():
					return
				}
			} else {
				select {
				case p.slots <- struct{}{}:
				default:
					goto drain
				}
			}
			ch := make(chan []byte, 1)
			queue = append(queue, ch)
			end := min(b, a+chunk-1)
			go func(start, end int64) {
				for i := 0; i < 4 && ctx.Err() == nil; i++ {
					data, e := p.fetch(ctx, start, end)
					if e == nil {
						ch <- data
						return
					}
					select {
					case <-ctx.Done():
					case <-time.After(time.Duration(i+1) * 150 * time.Millisecond):
					}
				}
				ch <- nil
			}(a, end)
			a = end + 1
		}
	drain:
		select {
		case <-ctx.Done():
			return
		case data := <-queue[0]:
			queue = queue[1:]
			_, err := w.Write(data)
			<-p.slots
			if err != nil || data == nil {
				return
			}
		}
	}
}

func (p *proxy) report(addr string) {
	data, _ := json.Marshal(map[string]any{"url": addr, "active": p.active.Load(), "bytes": p.total.Load()})
	f := p.Dir + "/state"
	if os.WriteFile(f+".new", data, 0600) == nil {
		os.Rename(f+".new", f)
	}
}
func main() {
	p := &proxy{}
	if json.NewDecoder(os.Stdin).Decode(p) != nil || p.N < 1 || p.N > 32 || p.Dir == "" {
		return
	}
	p.slots = make(chan struct{}, p.N)
	// Give each concurrent reader its own pool, even when HTTP/2 is negotiated.
	p.clients = make(chan *http.Client, p.N)
	for range p.N {
		tr := http.DefaultTransport.(*http.Transport).Clone()
		tr.Protocols = new(http.Protocols)
		tr.Protocols.SetHTTP1(true)
		tr.Protocols.SetHTTP2(true)
		p.clients <- &http.Client{Transport: tr, CheckRedirect: func(r *http.Request, via []*http.Request) error {
			if len(via) >= 10 {
				return fmt.Errorf("redirect limit")
			}
			if r.URL.Host != via[0].URL.Host || r.URL.Scheme != via[0].URL.Scheme {
				ra := r.Header.Get("Range")
				r.Header = make(http.Header)
				r.Header.Set("Range", ra)
				r.Header.Set("Accept-Encoding", "identity")
			}
			r.Header.Set("User-Agent", p.UA)
			return nil
		}}
	}
	ctx, cancel := context.WithTimeout(context.Background(), 6*time.Second)
	defer cancel()
	if _, e := p.fetch(ctx, 0, 0); e != nil || strings.Contains(p.mime, "mpegurl") || strings.Contains(p.mime, "dash+xml") || strings.HasPrefix(p.mime, "text/") {
		return
	}
	ln, e := net.Listen("tcp4", "127.0.0.1:0")
	if e != nil {
		return
	}
	var token [24]byte
	rand.Read(token[:])
	path := "/" + hex.EncodeToString(token[:])
	u, _ := url.Parse(p.URL)
	for _, ext := range []string{".mp4", ".mkv", ".webm", ".mov", ".avi"} {
		if strings.HasSuffix(strings.ToLower(u.Path), ext) {
			path += ext
		}
	}
	addr := "http://" + ln.Addr().String() + path
	mux := http.NewServeMux()
	mux.Handle(path, p)
	parent := os.Getppid()
	go func() {
		for {
			if os.Getppid() != parent {
				os.Exit(0)
			}
			p.report(addr)
			time.Sleep(time.Second)
		}
	}()
	(&http.Server{Handler: mux, ReadHeaderTimeout: 5 * time.Second}).Serve(ln)
}
