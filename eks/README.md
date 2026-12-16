Deixei prontos os workflows em .github/workflows/monitoring.yml e .github/workflows/newrelic.yml, os values.yaml e manifestos em eks/ (Grafana, Prometheus, Loki, Alloy, Tempo e New Relic), a documentação em eks/README-OBSERVABILITY.md e os 6 dashboards na pasta SolidaryTech - Phase 5

Sobre o banco SQL do projeto: o repositório já está configurado para usar o PostgreSQL/RDS vom variáveis de banco, sem precisar mexer no código.

Chave do New Relic (NEW_RELIC_LICENSE_KEY): <definir no GitHub Secret NEW_RELIC_LICENSE_KEY>
Variáveis para preencher/adequar ao ambiente:
GRAFANA_DB_HOST
GRAFANA_DB_PORT
GRAFANA_DB_NAME
GRAFANA_DB_USER
GRAFANA_DB_PASSWORD
GRAFANA_ADMIN_USER
GRAFANA_ADMIN_PASSWORD
NEW_RELIC_LICENSE_KEY
CLUSTER_NAME