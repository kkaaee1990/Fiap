# Runbook — SLO de latência do `donation-service`

**Alertas:** `DonationServiceLatencyFastBurn`, `…SlowBurn` (critical), `…BudgetErosion` (warning) e `ApplicationHPAMaxedOut` (warning)
**SLO:** 99% das requisições em `/donations` em até 300 ms em 30 dias · [definição](../README.md)

## Impacto
Doações lentas: o doador espera, desiste ou clica duas vezes. Ainda não é erro, mas antecede timeouts (e erros).

## 1. Confirmar
1. Dashboard SRE → linha *Contexto do hot path*: p95/p99 acima de 300 ms? O tráfego subiu junto?
2. Anotação de deploy antes da degradação?

## 2. Diagnosticar
1. **Onde está o tempo** (Tempo / New Relic): traces lentos de `donation-service`
   `{resource.service.name="donation-service" && duration > 300ms}`
   - Tempo no span `INSERT donations` ou `SELECT donations` → **banco** (CPU do RDS, locks, falta de índice; a listagem `GET /donations` cresce com o volume).
   - Tempo antes dos spans filhos → **CPU do pod** (throttling): compare uso e `limits` no dashboard *Services Metrics*.
   - Atraso fixo e igual em todas as requisições → `FAULT_LATENCY_MS` ligado em `config.env`.
2. **Saturação:**
   ```promql
   kube_horizontalpodautoscaler_status_current_replicas{namespace="application"}
   sum by (pod) (rate(container_cpu_cfs_throttled_periods_total{namespace="application",container="donation-service"}[5m]))
   ```

## 3. Mitigar
| Causa | Ação (sempre via Git) |
|---|---|
| CPU no limite / throttling | Aumentar `limits.cpu` ou `maxReplicas` e commit |
| Banco lento | Escalar a classe do RDS no Terraform (`rds_instance_class`) ou otimizar a consulta |
| Deploy recente | `git revert` e push na `main` |
| Injeção de latência | `FAULT_LATENCY_MS=0` em `config.env` e commit |

## 4. Encerrar
Mesmos passos do [runbook de disponibilidade](slo-availability.md#4-encerrar).
