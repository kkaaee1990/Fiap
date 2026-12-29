package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestFaultInjectorFromEnv(t *testing.T) {
	t.Setenv("FAULT_ERROR_RATE", "2")
	t.Setenv("FAULT_LATENCY_MS", "50")
	f := newFaultInjectorFromEnv()
	if f.errorRate != 1 {
		t.Errorf("errorRate = %v, esperado 1 (limitado ao intervalo 0..1)", f.errorRate)
	}
	if f.latency != 50*time.Millisecond {
		t.Errorf("latency = %v, esperado 50ms", f.latency)
	}
}

func TestFaultInjectorDisabledByDefault(t *testing.T) {
	t.Setenv("FAULT_ERROR_RATE", "")
	t.Setenv("FAULT_LATENCY_MS", "")
	if newFaultInjectorFromEnv().enabled() {
		t.Fatal("a injeção de falhas deve vir desligada")
	}
}

// Com 100% de falhas, /donations responde 503 e o erro entra no SLI; /health não é afetado.
func TestFaultInjectionCountsInSLI(t *testing.T) {
	t.Setenv("FAULT_ERROR_RATE", "1")
	t.Setenv("FAULT_LATENCY_MS", "")
	handler := (&App{}).handler(newHTTPMetrics())

	rec := httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/donations", nil))
	if rec.Code != http.StatusServiceUnavailable {
		t.Fatalf("/donations = %d, esperado 503", rec.Code)
	}

	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/health", nil))
	if rec.Code != http.StatusOK {
		t.Fatalf("/health = %d, esperado 200", rec.Code)
	}

	rec = httptest.NewRecorder()
	handler.ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/metrics", nil))
	want := `http_requests_total{method="GET",path="/donations",status="503"} 1`
	if !strings.Contains(rec.Body.String(), want) {
		t.Errorf("/metrics não contém %q", want)
	}
}
