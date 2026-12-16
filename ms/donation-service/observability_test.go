package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestRouteLabel(t *testing.T) {
	cases := map[string]string{
		"/donations":   "/donations",
		"/health":      "/health",
		"/metrics":     "/metrics",
		"/donations/1": "other",
		"/admin":       "other",
	}
	for path, want := range cases {
		if got := routeLabel(path); got != want {
			t.Errorf("routeLabel(%q) = %q, esperado %q", path, got, want)
		}
	}
}

// As métricas precisam sair com os nomes e labels consultados pelos dashboards de SLO.
func TestMetricsEndpoint(t *testing.T) {
	handler := (&App{}).handler(newHTTPMetrics())

	for _, req := range []*http.Request{
		httptest.NewRequest(http.MethodPost, "/donations", strings.NewReader("{")),
		httptest.NewRequest(http.MethodDelete, "/donations", nil),
		httptest.NewRequest(http.MethodGet, "/health", nil),
	} {
		handler.ServeHTTP(httptest.NewRecorder(), req)
	}

	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/metrics", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("/metrics retornou %d", rec.Code)
	}
	body, _ := io.ReadAll(rec.Body)
	out := string(body)

	for _, want := range []string{
		`http_requests_total{method="POST",path="/donations",status="400"} 1`,
		`http_requests_total{method="DELETE",path="/donations",status="405"} 1`,
		`http_request_duration_seconds_bucket{method="POST",path="/donations",status="400",le="0.3"} 1`,
		"go_goroutines",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("/metrics não contém %q", want)
		}
	}
	// Probes não entram no SLI
	if strings.Contains(out, `path="/health"`) {
		t.Error("/health não deveria ser contabilizado em http_requests_total")
	}
}
