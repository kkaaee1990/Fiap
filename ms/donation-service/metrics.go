package main

import (
	"net/http"
	"strconv"
	"time"

	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/collectors"
	"github.com/prometheus/client_golang/prometheus/promhttp"
)

// httpMetrics expõe as Golden Metrics consultadas pelo dashboard de SLO e pelos alertas:
//
//	http_requests_total{method, path, status}
//	http_request_duration_seconds{method, path, status}
//
// /health e /metrics ficam fora para não inflar o SLI de disponibilidade.
type httpMetrics struct {
	registry *prometheus.Registry
	requests *prometheus.CounterVec
	duration *prometheus.HistogramVec
}

func newHTTPMetrics() *httpMetrics {
	labels := []string{"method", "path", "status"}
	m := &httpMetrics{
		registry: prometheus.NewRegistry(),
		requests: prometheus.NewCounterVec(prometheus.CounterOpts{
			Name: "http_requests_total",
			Help: "Total de requisições HTTP atendidas, por método, rota e status.",
		}, labels),
		duration: prometheus.NewHistogramVec(prometheus.HistogramOpts{
			Name: "http_request_duration_seconds",
			Help: "Latência das requisições HTTP em segundos.",
			// 0.3s é o limite do SLO de latência do donation-service
			Buckets: []float64{0.005, 0.01, 0.025, 0.05, 0.1, 0.2, 0.3, 0.5, 1, 2.5, 5},
		}, labels),
	}
	m.registry.MustRegister(
		collectors.NewGoCollector(),
		collectors.NewProcessCollector(collectors.ProcessCollectorOpts{}),
		m.requests,
		m.duration,
	)

	// Séries de erro começam em zero: sem elas o SLI fica "No data" enquanto não há
	// falha, e o rate() perde o primeiro erro, o que atrasa o alerta em um scrape.
	m.requests.WithLabelValues(http.MethodPost, "/donations", "500")
	m.requests.WithLabelValues(http.MethodGet, "/donations", "500")
	return m
}

func (m *httpMetrics) handler() http.Handler {
	return promhttp.HandlerFor(m.registry, promhttp.HandlerOpts{})
}

// routeLabel limita a cardinalidade do label "path" às rotas conhecidas.
func routeLabel(path string) string {
	if path == "/donations" {
		return path
	}
	return "other"
}

func isProbe(path string) bool {
	return path == "/health" || path == "/metrics"
}

func (m *httpMetrics) middleware(next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if isProbe(r.URL.Path) {
			next.ServeHTTP(w, r)
			return
		}
		start := time.Now()
		rec := &statusRecorder{ResponseWriter: w, status: http.StatusOK}
		next.ServeHTTP(rec, r)

		path := routeLabel(r.URL.Path)
		status := strconv.Itoa(rec.status)
		m.requests.WithLabelValues(r.Method, path, status).Inc()
		m.duration.WithLabelValues(r.Method, path, status).Observe(time.Since(start).Seconds())
	})
}
