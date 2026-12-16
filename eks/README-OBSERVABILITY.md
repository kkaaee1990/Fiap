# Observabilidade & Monitoramento — SolidaryTech (Etapa 03)

## 1. Stack Provisionada (GitHub Actions + Self-Hosted Runner)
- **Namespace `monitoring`:** Prometheus, Alertmanager, Grafana, Loki, Grafana Alloy e Tempo.
- **Namespace `newrelic`:** New Relic Kubernetes Bundle (`nri-bundle` + eBPF + Logs + APM Operator).

## 2. GitHub Secrets Obrigatórias
- `AWS_ACCESS_KEY_ID_<ENV>`, `AWS_SECRET_ACCESS_KEY_<ENV>`, `AWS_SESSION_TOKEN_<ENV>`, `EKS_CLUSTER_NAME_<ENV>`
- `NEW_RELIC_LICENSE_KEY` (Chave Ingest License de 40 caracteres)
- `GRAFANA_DB_HOST`, `GRAFANA_DB_USER`, `GRAFANA_DB_PASSWORD` (RDS PostgreSQL criado pelo Terraform)

## 3. Instrumentação dos microsserviços

```
 ngo / donation / volunteer ──/metrics──▶ Prometheus ──▶ Grafana (Golden Metrics, SLO, Error Budget)
           │
           └──OTLP/HTTP :4318──▶ Grafana Alloy ──┬──▶ Tempo ──▶ Grafana (Distributed Traces)
                                                 └──▶ New Relic OTLP (APM · Distributed Tracing · AIOps)
 stdout (logs com trace_id) ──▶ Alloy ──▶ Loki ──▶ Grafana (log → trace)
```

| Serviço | Métricas (`/metrics`) | Traces (OpenTelemetry) |
|---|---|---|
| `donation-service` (Go) | `http_requests_total`, `http_request_duration_seconds` (`method`, `path`, `status`) + runtime Go | `otelhttp` (entrada), spans manuais do PostgreSQL, `otelaws` (SQS) |
| `ngo-service` (Flask) | `flask_http_request_total`, `flask_http_request_duration_seconds` (`method`, `status`, `endpoint`) | Flask + psycopg2 |
| `volunteer-service` (Flask) | idem | Flask + botocore (DynamoDB) |

- `/health` e `/metrics` **não** entram nas métricas nem nos traces, para não distorcer o SLI.
- Configuração no Kubernetes (`k8s/<serviço>/`): anotações `prometheus.io/scrape|port|path` no pod e,
  no ConfigMap, `OTEL_SERVICE_NAME`, `OTEL_EXPORTER_OTLP_ENDPOINT=http://alloy.monitoring.svc.cluster.local:4318`
  e `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf`. `OTEL_RESOURCE_ATTRIBUTES` leva pod, namespace e nó.
- Sem `OTEL_EXPORTER_OTLP_ENDPOINT` (docker-compose, testes) nenhum trace é enviado; as métricas continuam no ar.
- **New Relic**: os traces chegam pelo endpoint OTLP (`otlp.nr-data.net`) com a `NEW_RELIC_LICENSE_KEY`
  (secret `newrelic-otlp` no namespace `monitoring`, criado pelo workflow). Os serviços aparecem em
  *APM & Services → OpenTelemetry*. O `k8s-agents-operator` foi desativado: ele não instrumenta Go e
  duplicaria os traces dos serviços Python.
- Logs: cada linha traz `trace_id=… span_id=…`, permitindo sair de um erro no Loki direto para o trace.

## 4. Dashboards Provisionados (`SolidaryTech - Phase 5`)
1. `SolidaryTech · SRE — SLOs e Error Budget (donation-service)` (ver [docs/sre](../docs/sre/README.md))
2. `SolidaryTech - Distributed Traces (Tempo)`
3. `HTTP Metrics (Go + Flask)`
4. `Services Metrics (CPU / Memory / Network)`
5. `Cluster Metrics (Nodepool & Resources)`
6. `Logs (Loki)`
