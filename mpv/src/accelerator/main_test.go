package main

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

func TestStream(t *testing.T) {
	data := make([]byte, 16*chunk+121)
	for i := range data {
		data[i] = byte(i % 251)
	}
	var fail atomic.Bool
	origin := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.UserAgent() != "pan.baidu.com" {
			t.Error("UA")
		}
		if r.URL.Path == "/plain" {
			w.WriteHeader(200)
			return
		}
		if r.URL.Path == "/redirect" {
			http.Redirect(w, r, "/movie", 302)
			return
		}
		a, b, _ := bounds(r.Header.Get("Range"), int64(len(data)))
		if a == 1234 && !fail.Swap(true) {
			w.WriteHeader(503)
			return
		}
		w.Header().Set("Content-Range", fmt.Sprintf("bytes %d-%d/%d", a, b, len(data)))
		w.WriteHeader(206)
		for i := a; i <= b; i += 1 << 20 {
			time.Sleep(12 * time.Millisecond)
			w.Write(data[i:min(i+1<<20, b+1)])
		}
	}))
	defer origin.Close()
	p := &proxy{URL: origin.URL + "/plain", UA: "pan.baidu.com", clients: make(chan *http.Client, 16)}
	for range 16 {
		p.clients <- origin.Client()
	}
	if _, e := p.fetch(context.Background(), 0, 0); e == nil {
		t.Fatal("accepted 200")
	}
	p.URL = origin.URL + "/redirect"
	if _, e := p.fetch(context.Background(), 0, 0); e != nil {
		t.Fatal(e)
	}
	for _, n := range []int{1, 4, 8, 16} {
		p.N = n
		p.slots = make(chan struct{}, n)
		server := httptest.NewServer(p)
		for _, a := range []int{0, 1234, len(data) - 35} {
			req, _ := http.NewRequest("GET", server.URL, nil)
			req.Header.Set("Range", fmt.Sprintf("bytes=%d-", a))
			start := time.Now()
			resp, e := http.DefaultClient.Do(req)
			if e != nil {
				t.Fatal(e)
			}
			got, e := io.ReadAll(resp.Body)
			resp.Body.Close()
			if e != nil || !bytes.Equal(got, data[a:]) {
				t.Fatal(n, a, e)
			}
			if a == 0 {
				t.Logf("%d connections: %.1f MB/s", n, float64(len(got))/time.Since(start).Seconds()/1e6)
			}
		}
		server.Close()
	}
}
