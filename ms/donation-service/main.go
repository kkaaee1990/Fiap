package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/sqs"
	_ "github.com/jackc/pgx/v5/stdlib"
	"github.com/joho/godotenv"
	"go.opentelemetry.io/otel"
	"go.opentelemetry.io/otel/attribute"
	"go.opentelemetry.io/otel/codes"
	"go.opentelemetry.io/otel/trace"
)

type Donation struct {
	ID        int       `json:"id"`
	NgoID     int       `json:"ngo_id"`
	Amount    float64   `json:"amount"`
	DonorName string    `json:"donor_name"`
	Status    string    `json:"status"`
	CreatedAt time.Time `json:"created_at"`
}

type App struct {
	DB          *sql.DB
	SqsSvc      *sqs.Client
	SqsQueueURL string
}

func main() {
	_ = godotenv.Load()

	port := os.Getenv("PORT")
	if port == "" {
		port = "8082"
	}

	// Usado pelo HEALTHCHECK do Docker: a imagem distroless não tem curl.
	if len(os.Args) > 1 && os.Args[1] == "healthcheck" {
		if n, err := strconv.Atoi(port); err != nil || n < 1 || n > 65535 {
			logger.Error("PORT inválida", "port", port)
			os.Exit(1)
		}
		if err := probe("http://127.0.0.1:" + port + "/health"); err != nil {
			logger.Error("healthcheck falhou", "error", err)
			os.Exit(1)
		}
		return
	}

	tp, err := setupTracerProvider()
	if err != nil {
		logger.Error("falha ao configurar o OpenTelemetry", "error", err)
		os.Exit(1)
	}
	defer func() {
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		if err := tp.Shutdown(shutdownCtx); err != nil {
			logger.Error("falha ao encerrar o OpenTelemetry", "error", err)
		}
	}()

	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		logger.Error("DATABASE_URL é obrigatória")
		os.Exit(1)
	}

	db, err := sql.Open("pgx", dbURL)
	if err != nil {
		logger.Error("erro ao configurar o banco de dados", "error", err)
		os.Exit(1)
	}
	if err := db.Ping(); err != nil {
		logger.Error("erro ao conectar ao banco de dados", "error", err)
		os.Exit(1)
	}
	logger.Info("Conectado ao PostgreSQL (donation-service).")

	var sqsSvc *sqs.Client
	queueURL := os.Getenv("AWS_SQS_URL")
	region := os.Getenv("AWS_REGION")
	if queueURL != "" && region != "" {
		cfg, err := config.LoadDefaultConfig(context.Background(), config.WithRegion(region))
		if err != nil {
			logger.Error("erro ao carregar a configuração da AWS", "error", err)
			os.Exit(1)
		}
		sqsSvc = sqs.NewFromConfig(cfg)
		logger.Info("Integração com AWS SQS ativada.")
	}

	app := &App{DB: db, SqsSvc: sqsSvc, SqsQueueURL: queueURL}

	server := &http.Server{
		Addr:              ":" + port,
		Handler:           app.routes(),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      15 * time.Second,
		IdleTimeout:       60 * time.Second,
	}

	signals := make(chan os.Signal, 1)
	signal.Notify(signals, os.Interrupt, syscall.SIGTERM)
	go func() {
		<-signals
		shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
		defer cancel()
		if err := server.Shutdown(shutdownCtx); err != nil {
			logger.Error("falha ao encerrar o servidor HTTP", "error", err)
		}
	}()

	logger.Info("donation-service rodando", "port", port)
	if err := server.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
		logger.Error("erro do servidor HTTP", "error", err)
		os.Exit(1)
	}
}

// probe faz uma requisição GET e retorna erro se o status não for 200.
func probe(url string) error {
	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()

	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil) // #nosec G704 -- URL fixa em 127.0.0.1, porta validada
	if err != nil {
		return err
	}
	resp, err := http.DefaultClient.Do(req) // #nosec G704 -- URL fixa em 127.0.0.1, porta validada
	if err != nil {
		return err
	}
	defer func() { _ = resp.Body.Close() }()

	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("status inesperado: %d", resp.StatusCode)
	}
	return nil
}

func (a *App) routes() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/health", a.HealthHandler)
	mux.HandleFunc("/donations", a.DonationHandler)

	m := newHTTPMetrics()
	mux.Handle("/metrics", m.handler())
	return newHTTPHandler(m.middleware(mux))
}

func writeJSON(w http.ResponseWriter, status int, body any) {
	w.WriteHeader(status)
	if err := json.NewEncoder(w).Encode(body); err != nil {
		logger.Error("erro ao escrever resposta", "error", err)
	}
}

func (a *App) HealthHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok", "service": "donation-service"})
}

func (a *App) DonationHandler(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Content-Type", "application/json")
	l := loggerFrom(r.Context())

	if r.Method == http.MethodPost {
		var d Donation
		if err := json.NewDecoder(r.Body).Decode(&d); err != nil {
			l.Info("payload inválido", "error", err)
			http.Error(w, `{"error":"Payload inválido"}`, http.StatusBadRequest)
			return
		}

		d.Status = "APPROVED" // Simulação de gateway de pagamento
		dbCtx, dbSpan := startDBSpan(r.Context(), "insert", "INSERT INTO donations (ngo_id, amount, donor_name, status) VALUES ($1, $2, $3, $4) RETURNING id, created_at")
		defer dbSpan.End()
		err := a.DB.QueryRowContext(dbCtx,
			"INSERT INTO donations (ngo_id, amount, donor_name, status) VALUES ($1, $2, $3, $4) RETURNING id, created_at",
			d.NgoID, d.Amount, d.DonorName, d.Status,
		).Scan(&d.ID, &d.CreatedAt)

		if err != nil {
			dbSpan.RecordError(err)
			dbSpan.SetStatus(codes.Error, err.Error())
			l.Error("erro ao salvar doação", "error", err)
			http.Error(w, `{"error":"Erro interno"}`, http.StatusInternalServerError)
			return
		}

		if a.SqsSvc != nil {
			go a.sendNotificationEvent(context.WithoutCancel(r.Context()), d)
		}

		writeJSON(w, http.StatusCreated, d)
		return
	}

	if r.Method == http.MethodGet {
		dbCtx, dbSpan := startDBSpan(r.Context(), "select", "SELECT id, ngo_id, amount, donor_name, status, created_at FROM donations ORDER BY id DESC")
		defer dbSpan.End()
		rows, err := a.DB.QueryContext(dbCtx, "SELECT id, ngo_id, amount, donor_name, status, created_at FROM donations ORDER BY id DESC")
		if err != nil {
			l.Error("erro ao consultar doações", "error", err)
			http.Error(w, `{"error":"Erro interno"}`, http.StatusInternalServerError)
			return
		}
		defer func() { _ = rows.Close() }()

		donations := []Donation{}
		for rows.Next() {
			var d Donation
			if err := rows.Scan(&d.ID, &d.NgoID, &d.Amount, &d.DonorName, &d.Status, &d.CreatedAt); err != nil {
				l.Error("erro ao ler doação", "error", err)
				http.Error(w, `{"error":"Erro interno"}`, http.StatusInternalServerError)
				return
			}
			donations = append(donations, d)
		}
		if err := rows.Err(); err != nil {
			dbSpan.RecordError(err)
			dbSpan.SetStatus(codes.Error, err.Error())
			l.Error("erro ao listar doações", "error", err)
			http.Error(w, `{"error":"Erro interno"}`, http.StatusInternalServerError)
			return
		}

		writeJSON(w, http.StatusOK, donations)
		return
	}

	http.Error(w, `{"error":"Método não permitido"}`, http.StatusMethodNotAllowed)
}

func (a *App) sendNotificationEvent(ctx context.Context, d Donation) {
	tracer := otel.Tracer("donation-service")
	ctx, span := tracer.Start(ctx, "send donation notification", trace.WithSpanKind(trace.SpanKindClient))
	defer span.End()

	body, err := json.Marshal(d)
	if err != nil {
		span.RecordError(err)
		span.SetStatus(codes.Error, err.Error())
		loggerFrom(ctx).Error("falha ao preparar evento SQS", "error", err)
		return
	}

	ctx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()

	_, err = a.SqsSvc.SendMessage(ctx, &sqs.SendMessageInput{
		MessageBody: aws.String(string(body)),
		QueueUrl:    aws.String(a.SqsQueueURL),
	})
	if err != nil {
		span.RecordError(err)
		span.SetStatus(codes.Error, err.Error())
		loggerFrom(ctx).Error("falha ao despachar evento SQS", "error", err)
	}
}

func startDBSpan(ctx context.Context, operation, statement string) (context.Context, trace.Span) {
	tracer := otel.Tracer("donation-service")
	ctx, span := tracer.Start(ctx, "db "+operation,
		trace.WithSpanKind(trace.SpanKindClient),
		trace.WithAttributes(
			attribute.String("db.system", "postgresql"),
			attribute.String("db.operation", operation),
			attribute.String("statement", statement),
		),
	)
	return ctx, span
}
