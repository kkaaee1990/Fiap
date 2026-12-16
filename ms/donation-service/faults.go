package main

import (
	"log"
	"math/rand/v2"
	"net/http"
	"os"
	"strconv"
	"time"
)

// faultInjector simula incidentes no hot path para exercitar SLOs, alertas e runbooks
// (chaos engineering controlado). Desligado por padrão; ligado via ConfigMap (GitOps):
//
//	FAULT_ERROR_RATE  fração de requisições em /donations que recebem 503 (0 a 1)
//	FAULT_LATENCY_MS  atraso adicional em /donations, em milissegundos
type faultInjector struct {
	errorRate float64
	latency   time.Duration
}

func newFaultInjectorFromEnv() *faultInjector {
	f := &faultInjector{}
	if v, err := strconv.ParseFloat(os.Getenv("FAULT_ERROR_RATE"), 64); err == nil {
		f.errorRate = min(max(v, 0), 1)
	}
	if v, err := strconv.Atoi(os.Getenv("FAULT_LATENCY_MS")); err == nil && v > 0 {
		f.latency = time.Duration(min(v, 10_000)) * time.Millisecond
	}
	return f
}

func (f *faultInjector) enabled() bool {
	return f.errorRate > 0 || f.latency > 0
}

func (f *faultInjector) middleware(next http.Handler) http.Handler {
	if !f.enabled() {
		return next
	}
	log.Printf("ATENÇÃO: injeção de falhas ativa em /donations (erro=%.1f%%, latência=+%s)",
		f.errorRate*100, f.latency)

	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path != "/donations" {
			next.ServeHTTP(w, r)
			return
		}
		if f.latency > 0 {
			select {
			case <-time.After(f.latency):
			case <-r.Context().Done():
				return
			}
		}
		if f.errorRate > 0 && rand.Float64() < f.errorRate { // #nosec G404 -- sorteio de falha simulada, sem uso criptográfico
			w.Header().Set("Content-Type", "application/json")
			http.Error(w, `{"error":"Falha injetada (FAULT_ERROR_RATE)"}`, http.StatusServiceUnavailable)
			return
		}
		next.ServeHTTP(w, r)
	})
}
