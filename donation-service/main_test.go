package main

import (
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

// Os cenários abaixo não dependem de banco de dados nem de AWS.
func TestRoutes(t *testing.T) {
	cases := []struct {
		name     string
		method   string
		path     string
		body     string
		status   int
		contains string
	}{
		{"health", http.MethodGet, "/health", "", http.StatusOK, `"service":"donation-service"`},
		{"payload inválido", http.MethodPost, "/donations", "{", http.StatusBadRequest, "Payload inválido"},
		{"método não permitido", http.MethodDelete, "/donations", "", http.StatusMethodNotAllowed, "Método não permitido"},
		{"rota inexistente", http.MethodGet, "/nao-existe", "", http.StatusNotFound, ""},
	}

	handler := (&App{}).routes()

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			req := httptest.NewRequest(tc.method, tc.path, strings.NewReader(tc.body))
			rec := httptest.NewRecorder()

			handler.ServeHTTP(rec, req)

			if rec.Code != tc.status {
				t.Fatalf("status = %d, esperado %d", rec.Code, tc.status)
			}
			if !strings.Contains(rec.Body.String(), tc.contains) {
				t.Fatalf("corpo %q não contém %q", rec.Body.String(), tc.contains)
			}
		})
	}
}

func TestProbe(t *testing.T) {
	ok := httptest.NewServer((&App{}).routes())
	defer ok.Close()

	if err := probe(ok.URL + "/health"); err != nil {
		t.Fatalf("esperava sucesso, obteve %v", err)
	}
	if err := probe(ok.URL + "/nao-existe"); err == nil {
		t.Fatal("esperava erro para status 404")
	}
	if err := probe("http://127.0.0.1:1/health"); err == nil {
		t.Fatal("esperava erro de conexão")
	}
}
