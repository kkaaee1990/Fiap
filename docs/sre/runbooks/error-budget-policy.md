# Runbook — Política de Error Budget

**Alertas:** `DonationServiceErrorBudgetLow` (< 25%, warning) e `DonationServiceErrorBudgetExhausted` (≤ 0, critical)

Este alerta não indica um incidente em andamento: ele indica que a **confiabilidade acumulada do mês**
está em risco. A resposta é uma decisão de engenharia e produto, não um comando.

## Budget < 25% (`ErrorBudgetLow`)
1. Identifique no dashboard SRE quais períodos consumiram o budget (gráfico *Error Budget restante*) e relacione com os incidentes e deploys (anotações).
2. Só entram na `main` **correções e melhorias de confiabilidade**. Funcionalidades novas esperam.
3. Deploys em horário comercial, com alguém acompanhando o dashboard por 15 min.
4. Post-mortem dos incidentes que mais consumiram, se ainda não houver.

## Budget esgotado (`ErrorBudgetExhausted`)
1. **Freeze de funcionalidades** até o budget de 30 dias voltar a ficar positivo.
2. Comunique as ONGs parceiras se o **SLA (99,5%)** também estiver em risco (ver [SLA](../README.md#3-sla--acordo-com-as-ongs-parceiras)).
3. Plano de ação com responsáveis e prazos, revisado semanalmente até a recuperação.
4. Revise se o SLO continua adequado. Ele só muda por decisão registrada e documentada, nunca para "silenciar" o alerta.

## Exceções
Correções de segurança e de incidentes ativos sempre podem ser implantadas, mesmo com o freeze.
