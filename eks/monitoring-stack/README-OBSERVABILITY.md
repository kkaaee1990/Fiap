# Observabilidade & Monitoramento — SolidaryTech (Etapa 03)

## 1. Stack Provisionada (GitHub Actions + Self-Hosted Runner)
- **Namespace `monitoring`:** Prometheus, Alertmanager, Grafana, Loki, Grafana Alloy e Tempo.
- **Namespace `newrelic`:** New Relic Kubernetes Bundle (`nri-bundle` + eBPF + Logs + APM Operator).

## 2. GitHub Secrets Obrigatórias
- `AWS_ACCESS_KEY_ID_<ENV>`, `AWS_SECRET_ACCESS_KEY_<ENV>`, `AWS_SESSION_TOKEN_<ENV>`, `EKS_CLUSTER_NAME_<ENV>`
- `NEW_RELIC_LICENSE_KEY` (Chave Ingest License de 40 caracteres)
- `GRAFANA_DB_HOST`, `GRAFANA_DB_USER`, `GRAFANA_DB_PASSWORD` (RDS PostgreSQL criado pelo Terraform)

## 3. Como Plugar os Microsserviços (`donation-service`, `ngo-service`, `volunteer-service`)
Implantar no namespace `application` com:
- **Annotations:** `prometheus.io/scrape: "true"`, `prometheus.io/port: "8080"`, `prometheus.io/path: "/metrics"`
- **Env Vars OTLP:** `OTEL_SERVICE_NAME=<servico>`, `OTEL_EXPORTER_OTLP_ENDPOINT=http://alloy.monitoring.svc.cluster.local:4318`, `OTEL_EXPORTER_OTLP_PROTOCOL=http/protobuf`

## 4. Dashboards Provisionados (`SolidaryTech - Phase 5`)
1. `SolidaryTech - SRE Golden Metrics, SLOs & Error Budget`
2. `SolidaryTech - Distributed Traces (Tempo)`
3. `HTTP Metrics (Go + Flask)`
4. `Services Metrics (CPU / Memory / Network)`
5. `Cluster Metrics (Nodepool & Resources)`
6. `Logs (Loki)`
