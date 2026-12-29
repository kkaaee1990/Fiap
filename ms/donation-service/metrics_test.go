package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// As métricas precisam sair com os nomes e labels consultados pelo dashboard e pelo alerta.
func TestMetricsEndpoint(t *testing.T) {
	handler := (&App{}).routes()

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
	out := rec.Body.String()

	for _, want := range []string{
		`http_requests_total{method="POST",path="/donations",status="400"} 1`,
		`http_requests_total{method="DELETE",path="/donations",status="405"} 1`,
		`http_requests_total{method="POST",path="/donations",status="500"} 0`,
		`http_request_duration_seconds_bucket{method="POST",path="/donations",status="400",le="0.3"} 1`,
	} {
		if !strings.Contains(out, want) {
			t.Errorf("/metrics não contém %q", want)
		}
	}
	if strings.Contains(out, `path="/health"`) {
		t.Error("/health não deveria contar em http_requests_total")
	}
}
