# FinOps: como coletar as evidências

## 1. Tags

Lista os recursos com a tag do projeto, para o print do relatório:

```bash
aws resourcegroupstaggingapi get-resources --region us-east-1 \
  --tag-filters Key=Project,Values=SolidaryTech Key=CostCenter,Values=NGO-Core \
  --query 'ResourceTagMappingList[].ResourceARN' --output table
```

O valor de `Environment` vem do `tfvars`: `Production` em `prd` e `dr`, `Developer` em `dev`.
O desafio pede `Production`, então gere o print no ambiente `prd`.

Volumes e load balancers criados pelo Kubernetes, e não pelo Terraform, ainda ficam sem essas tags.

## 2. Rightsizing

Rode no Prometheus depois de pelo menos 24 horas de uso, incluindo um período com carga.

CPU, em núcleos (p95):

```promql
quantile_over_time(0.95, sum by (container) (rate(container_cpu_usage_seconds_total{namespace="application",container!=""}[5m]))[24h:5m])
```

Memória, em MiB (pico):

```promql
max_over_time(max by (container) (container_memory_working_set_bytes{namespace="application",container!=""})[24h:5m]) / 1024 / 1024
```

A consulta de CPU soma todas as réplicas: divida pelo número de pods quando houver mais de um.

| Campo em `ms/*/deploy/values.yaml` | Regra |
|---|---|
| `requests.cpu` | p95 × 1,2 |
| `requests.memory` | pico × 1,2 |
| `limits.memory` | pico × 1,5 |
| `limits.cpu` | 2 × `requests.cpu`, no mínimo |

Anote o antes e o depois na tabela do relatório.
