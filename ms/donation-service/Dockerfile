# STAGE BUILD
FROM golang:1.27-alpine AS builder

WORKDIR /src
COPY go.* ./
COPY *.go ./

RUN go mod download && go mod tidy && CGO_ENABLED=0 GOOS=linux go build -o /out/donation-service .

# STAGE RUN
FROM alpine:3.25 AS runtime

RUN apk --no-cache add ca-certificates curl

RUN adduser -D -u 10001 donation-service

WORKDIR /src

COPY --from=builder /out/donation-service .

USER donation-service

EXPOSE 8082

#HEALTHCHECK --interval=15s --timeout=5s --start-period=10s --retries=3 CMD ["./donation-service", "healthcheck"]

ENTRYPOINT ["./donation-service"]
