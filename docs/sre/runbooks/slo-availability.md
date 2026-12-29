# Runbook — SLO de disponibilidade do `donation-service`

**Alertas:** `DonationServiceAvailabilityFastBurn`, `…SlowBurn` (critical, page) e `…BudgetErosion` (warning, ticket)
**SLO:** 99,9% das requisições em `/donations` sem 5xx em 30 dias · [definição](../README.md)

## Impacto
Doadores recebendo erro ao doar ou consultar doações. Cada minuto com 100% de falha consome ~2,3% do budget mensal.

## 1. Confirmar (2 min)
1. Dashboard **SolidaryTech · SRE — SLOs e Error Budget**: o SLI de 5 min caiu? Desde quando?
2. Existe uma **anotação de deploy** (roxa) logo antes da queda? Se sim, a causa provável é a mudança: vá para **Mitigar**.
3. Erros em todos os pods ou em um só?
   ```promql
   sum by (pod, status) (rate(http_requests_total{service="donation-service",path="/donations",status=~"5.."}[5m]))
   ```

## 2. Diagnosticar (5 min)
1. **Trace com erro** (Grafana → Explore → Tempo):
   `{resource.service.name="donation-service" && status = error}`. No New Relic: *APM & Services → donation-service → Errors*.
   - Span `INSERT donations` com erro → **PostgreSQL** (conexões, credenciais, RDS indisponível).
   - Span `SQS.SendMessage` com erro → o envio é assíncrono e **não** gera 5xx: olhe a DLQ e as permissões.
   - Corpo `Falha injetada (FAULT_ERROR_RATE)` → injeção de falhas ligada em `k8s/donation-service/config.env`.
2. **Logs** do mesmo período (Loki): `{namespace="application", container="donation-service"} |= "Erro"`.
3. **Estado dos pods:** `kubectl -n application get pods -l app.kubernetes.io/name=donation-service` e `kubectl -n application describe pod <pod>`.
4. **Banco:** RDS `rds-solidary-donation` no console (CPU, conexões, eventos) ou `aws rds describe-events --source-identifier rds-solidary-donation --duration 60`.

## 3. Mitigar
| Causa | Ação |
|---|---|
| Deploy recente (imagem ou config) | `git revert <commit>` e push na `main`: o Argo CD aplica em ≤ 60 s. Alternativa: Argo CD → app `donation-service` → *History and rollback* |
| Injeção de falhas esquecida | `FAULT_ERROR_RATE=0` em `config.env` e commit |
| Pods sem recursos / OOMKilled | Aumentar `limits` em `k8s/donation-service/deployment.yaml` e commit |
| Pico de tráfego com HPA no máximo | Aumentar `maxReplicas` em `hpa.yaml` e commit; verificar capacidade dos nós |
| RDS indisponível ou lotado | Seguir o PCN (seção DR); considerar restauração point-in-time |

Evite `kubectl edit` no cluster: o Argo CD (selfHeal) desfaz a alteração. Toda mitigação passa pelo Git.

## 4. Encerrar
- O alerta resolve sozinho quando a janela curta (5 min) volta ao normal.
- Registre o **budget consumido** (gráfico *Error Budget restante*), o MTTD e o MTTR.
- Incidente que consumiu > 20% do budget, ou SEV1: **post-mortem obrigatório** e comunicação às ONGs conforme o SLA.
