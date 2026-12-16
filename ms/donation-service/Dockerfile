# syntax=docker/dockerfile:1

# ---- build: compila um binário estático ----
FROM golang:1.27-alpine AS builder

WORKDIR /src
# Dependências primeiro: a camada só é refeita quando go.mod/go.sum mudam
COPY go.mod go.sum ./
RUN go mod download && go mod verify
COPY *.go ./
RUN CGO_ENABLED=0 GOOS=linux go build -trimpath -ldflags="-s -w" -o /out/donation-service .

# ---- runtime: imagem distroless, sem shell e sem root ----
FROM gcr.io/distroless/static-debian13:nonroot AS runtime

COPY --from=builder /out/donation-service /donation-service

ENV PORT=8082
USER 65532:65532
EXPOSE 8082

HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 \
    CMD ["/donation-service", "healthcheck"]

ENTRYPOINT ["/donation-service"]
