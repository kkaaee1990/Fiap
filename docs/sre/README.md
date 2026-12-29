# SRE — Confiabilidade do `donation-service`

O `donation-service` é o **caminho crítico** da SolidaryTech: se ele falha, a doação não acontece.
Este documento define formalmente os indicadores (SLI), os objetivos (SLO), o acordo com as ONGs
parceiras (SLA), a política de Error Budget e como a stack de observabilidade reduz o MTTR.

| Item | Onde está |
|---|---|
| Regras de SLI, Error Budget e alertas | `eks/prometheus/values.yaml` (`serverFiles`), geradas por [`tools/generate_rules.py`](tools/generate_rules.py) |
| Testes unitários das regras (promtool) | [`eks/prometheus/tests/slo-donation-service.test.yml`](../../eks/prometheus/tests/slo-donation-service.test.yml) |
| Dashboard SRE | Grafana → *SolidaryTech - Phase 5* → **SolidaryTech · SRE — SLOs e Error Budget**, gerado por [`tools/generate_dashboard.py`](tools/generate_dashboard.py) |
| Runbooks | [`runbooks/`](runbooks/) |
| Teste de carga com os SLOs como critério | [`k8s/load-test/`](../../k8s/load-test/) |

---

## 1. SLIs — Service Level Indicators

Os dois SLIs vêm das **Golden Metrics** expostas pelo próprio serviço em `/metrics`
(`http_requests_total` e `http_request_duration_seconds`), coletadas pelo Prometheus a cada 1 minuto.

**Requisições válidas:** todas as requisições HTTP recebidas em `/donations` (`POST` para doar e
`GET` para consultar). Ficam de fora `/health` e `/metrics`, que são tráfego de infraestrutura
(probes e scrape). Se entrassem, o SLI pareceria melhor do que a experiência real do doador.

| SLI | Tipo (Golden Signal) | Evento bom | Fórmula (PromQL) |
|---|---|---|---|
| **Disponibilidade** | Erros | Resposta **sem** status 5xx | `1 − sum(rate(http_requests_total{path="/donations",status=~"5.."}[w])) / sum(rate(http_requests_total{path="/donations"}[w]))` |
| **Latência** | Latência | Resposta em **até 300 ms** | `sum(rate(http_request_duration_seconds_bucket{path="/donations",le="0.3"}[w])) / sum(rate(http_request_duration_seconds_count{path="/donations"}[w]))` |

Decisões de desenho:

- **Erros 4xx não contam contra o SLI.** Payload inválido é erro do cliente, não do serviço.
- **Latência por limiar, não por média ou percentil.** "99% das doações em até 300 ms" vira uma
  proporção de eventos bons, com o mesmo cálculo de Error Budget da disponibilidade. O histograma
  tem um bucket exato em 0,3 s para isso.
- **Medição no servidor.** Ela não enxerga falhas antes do pod (por exemplo, todos os pods fora do ar:
  não existe requisição para contar). Essa lacuna é coberta pelo alerta `DonationServiceDown` e,
  no próximo passo, pelo monitoramento sintético do New Relic.
- O tráfego `GET /donations` entra no mesmo SLI: listar doações também é jornada do doador.

## 2. SLOs — Service Level Objectives

| SLO | Objetivo | Janela | Error Budget | Equivale a |
|---|---|---|---|---|
| Disponibilidade | **99,9%** das requisições válidas sem 5xx | 30 dias móveis | 0,1% | ~**43 min** de indisponibilidade total por mês, ou 1 erro a cada 1.000 requisições |
| Latência | **99%** das requisições válidas em **≤ 300 ms** | 30 dias móveis | 1% | 1 requisição lenta a cada 100 |

Por que esses números:

- **99,9%** é o padrão para um fluxo transacional crítico rodando numa única região AWS com
  nós SPOT. 99,99% (~4 min/mês) exigiria multi-região ativo-ativo, fora do orçamento da ONG
  (ver FinOps). 99% (~7 h/mês) seria permissivo demais para o momento em que a plataforma está
  na mídia.
- **300 ms** é folga suficiente para uma inserção no PostgreSQL e o enfileiramento assíncrono no
  SQS, e fica bem abaixo do limiar em que o doador percebe lentidão (~1 s).
- **Janela de 30 dias móveis**, e não mês-calendário: um incidente no dia 31 não "zera" no dia 1º.
  Por isso o Prometheus guarda **35 dias** de histórico.

## 3. SLA — acordo com as ONGs parceiras

O SLA é o compromisso **externo** e por isso é mais folgado que o SLO interno. A diferença é a
margem para a equipe agir antes de quebrar uma promessa.

| Cláusula | Compromisso |
|---|---|
| **Disponibilidade mensal** do recebimento de doações | **≥ 99,5%** (~3h36min de indisponibilidade/mês), medida pelo SLI de disponibilidade |
| Comunicação de incidente crítico (SEV1) | Aviso às ONGs afetadas em até **30 min** do início (e-mail e página de status) |
| Atualizações durante o incidente | A cada **60 min** até a resolução |
| Relatório pós-incidente (post-mortem) | Publicado em até **5 dias úteis** para incidentes SEV1/SEV2 |
| Manutenção programada | Avisada com **72 h** de antecedência, fora do horário de pico, e não conta no SLA |
| Exclusões | Indisponibilidade de provedores externos de pagamento, força maior e uso abusivo da API |
| Em caso de violação | Relatório de transparência às ONGs, plano de ação com prazos e congelamento de novas funcionalidades até a recuperação. Como a plataforma é gratuita para as ONGs, não há créditos financeiros: a compensação é prioridade e transparência |

**Hierarquia:** SLA 99,5% < **SLO 99,9%** < meta interna de engenharia (~99,95%). Quando o SLO é
ameaçado, os alertas e a política de Error Budget agem bem antes de o SLA estar em risco.

## 4. Política de Error Budget

O Error Budget transforma confiabilidade em decisão de produto: enquanto há budget, a equipe
entrega funcionalidades; quando ele acaba, a prioridade passa a ser confiabilidade.

| Budget restante (30d) | Estado | O que a equipe faz |
|---|---|---|
| > 50% | 🟢 Normal | Deploys normais via GitOps, a qualquer momento |
| 25% – 50% | 🟡 Atenção | Revisar mudanças de risco; deploys só em horário comercial, com alguém observando o dashboard |
| < 25% | 🟠 Restrito (alerta `ErrorBudgetLow`) | Apenas correções e melhorias de confiabilidade; post-mortem dos incidentes que mais consumiram |
| ≤ 0% | 🔴 Congelado (alerta `ErrorBudgetExhausted`) | **Freeze de funcionalidades** até o budget voltar a ficar positivo; comunicação às ONGs conforme o SLA |

Regras adicionais:

- Um único incidente que consuma **> 20% do budget** exige post-mortem, mesmo com budget sobrando.
- Detalhes operacionais em [`runbooks/error-budget-policy.md`](runbooks/error-budget-policy.md).

## 5. Alertas — multi-window, multi-burn-rate

Em vez de alertar por "taxa de erro > X%" (ruidoso, e cego para degradações lentas), os alertas
medem a **velocidade de consumo do Error Budget** (burn rate). Burn rate 1x consome exatamente o
budget em 30 dias. Cada alerta exige que a janela longa **e** a curta estejam acima do limite: a
longa dá significância, a curta garante que o problema **ainda está acontecendo**, o que faz o
alerta resolver rápido depois da correção.

| Alerta | Burn rate | Janelas | Budget consumido até disparar | Severidade | Ação |
|---|---|---|---|---|---|
| `…FastBurn` | 14,4x | 1h **e** 5m | 2% em 1h | `critical` | Page imediato |
| `…SlowBurn` | 6x | 6h **e** 30m | 5% em 6h | `critical` | Page |
| `…BudgetErosion` | 1x | 3d **e** 6h | 10% em 3 dias | `warning` | Ticket (horário comercial) |
| `DonationServiceErrorBudgetLow` | — | 30d | budget < 25% | `warning` | Política de Error Budget |
| `DonationServiceErrorBudgetExhausted` | — | 30d | budget ≤ 0 | `critical` | Freeze |
| `DonationServiceDown` | — | 2 min | — | `critical` | Page |
| `ApplicationPodCrashLooping` | — | 15 min | — | `warning` | Diagnóstico |
| `ApplicationHPAMaxedOut` | — | 15 min | — | `warning` | Capacidade |

São 3 alertas de burn rate para cada SLO (disponibilidade e latência). No Alertmanager:

- **Agrupamento** por `alertname`, `service` e `slo`, para não gerar uma notificação por pod.
- **Inibição** do ticket quando o page do mesmo SLO já disparou.
- **Inibição** dos alertas de burn quando o serviço está totalmente fora (`DonationServiceDown`
  já explica a causa).

Os destinos das notificações (Slack, e-mail ou webhook de ITSM) entram na etapa de ITSM.

**Por que um incidente pequeno demora mais para alertar:** a janela de 1h dilui um problema que
acabou de começar. Com 5% de erros, o burn rate de 1h só passa de 14,4x depois de ~17 minutos.
É o comportamento desejado: o page só acontece quando o budget está de fato ameaçado, sem acordar
ninguém por oscilações. O dashboard mostra o burn rate de 5 min subindo **na hora**, para quem
estiver olhando.

Toda regra tem **teste unitário** (promtool) com cenários de tráfego saudável, 5% de erros
(precisa disparar FastBurn), latência degradada (precisa disparar SlowBurn, mas não FastBurn) e
serviço fora do ar. Os testes rodam no CI a cada mudança.

## 6. Dashboard SRE

O dashboard **SolidaryTech · SRE — SLOs e Error Budget** foca só nos SLOs e no consumo do budget:

1. **Objetivos (30 dias):** SLI de disponibilidade e de latência contra o SLO, budget restante
   (%) de cada SLO, minutos de indisponibilidade ainda permitidos no mês e burn rate atual.
2. **Consumo do Error Budget:** evolução do budget restante e burn rate nas janelas de 1h, 6h e 3d,
   com as linhas de 1x, 6x e 14,4x que disparam os alertas.
3. **SLIs em tempo real e alertas:** SLI de 5 minutos contra o objetivo e a tabela de alertas ativos.
4. **Contexto** (recolhido): tráfego, erros e latência p95/p99 do hot path.

Os **deploys do Argo CD aparecem como anotações** nos gráficos: se o budget começa a cair logo
depois de um deploy, a causa provável está identificada em segundos.

## 7. MTTR — como a stack reduz o tempo de recuperação

**MTTR = tempo para detectar (MTTD) + tempo para diagnosticar + tempo para mitigar e recuperar.**
Cada parte da plataforma atua em uma fase:

| Fase | Sem a stack | Com a stack da SolidaryTech |
|---|---|---|
| **Detectar** | Reclamação de ONG ou doador (horas) | Incidente grave (≥ 50% de falhas): `FastBurn` em **~4–5 min**; serviço totalmente fora: `DonationServiceDown` em ~3 min; degradação parcial (ex.: 5% de erros): `FastBurn` em ~20 min, quando ~2% do budget já foi gasto, e `SlowBurn` pega erosões ainda mais lentas; anomalias pela IA do New Relic (etapa AIOps) |
| **Diagnosticar** | SSH, `kubectl logs` em cada pod, tentativa e erro | Alerta → **runbook** com o passo a passo → dashboard SRE (qual SLO, desde quando, coincide com deploy?) → **trace** da requisição com erro no Tempo ou New Relic (o span mostra se a falha está no PostgreSQL, no SQS ou no código) → **log com o mesmo `trace_id`** no Loki |
| **Mitigar** | Correção manual e deploy às pressas | **Rollback GitOps:** `git revert` do commit da imagem ou da config, e o Argo CD aplica em ≤ 60 s. A UI do Argo CD também faz rollback para a revisão anterior em 1 clique. Configurações (`config.env`) geram rollout automático |
| **Recuperar sozinho** (sem humano) | — | **Liveness/readiness probes** reiniciam pods travados e tiram pods doentes do balanceamento; **HPA** absorve picos de acesso; **PDB** + `maxUnavailable: 0` mantêm pods de doação durante interrupções SPOT e rollouts; **desligamento gracioso** evita 5xx em deploys; **Argo CD selfHeal** desfaz alterações manuais; a **DLQ do SQS** guarda eventos que falharam |

Metas de referência para a SolidaryTech (medidas no *game day* abaixo e acompanhadas nos post-mortems):

| Indicador | Meta |
|---|---|
| MTTD de incidente grave (≥ 50% de falhas ou serviço fora) | ≤ 5 min |
| MTTD de degradação parcial (≈ 5% de erros) | ≤ 25 min, com ≤ 2% do budget consumido |
| MTTR com rollback GitOps | ≤ 15 min |
| Incidentes detectados por alerta, e não por usuário | ≥ 90% |

## 8. Game day — demonstração do ciclo completo (vídeo)

A injeção de falhas (`FAULT_ERROR_RATE` / `FAULT_LATENCY_MS` em `k8s/donation-service/config.env`)
simula um incidente real de forma controlada e **100% via GitOps**:

1. **Tráfego:** `kubectl apply -k k8s/load-test` (5 doações/s por 15 min). O dashboard mostra os
   SLIs em ~100%.
2. **Incidente:** commit com `FAULT_ERROR_RATE=0.5` em `config.env`. O Argo CD faz o rollout
   (anotação de deploy no dashboard) e metade das doações passa a receber 503.
3. **Detecção:** o SLI de 5 min cai para ~50%, o burn rate de 1h dispara e, em ~4–5 min,
   `DonationServiceAvailabilityFastBurn` passa de *pending* para *firing*. **Anote o horário: MTTD.**
4. **Diagnóstico:** abra o runbook do alerta. No Tempo ou New Relic, os traces com erro mostram a
   resposta `Falha injetada`; no Loki, o mesmo `trace_id`.
5. **Mitigação:** `git revert` do commit, e o Argo CD aplica a versão anterior.
6. **Recuperação:** o SLI volta a 100%, o alerta resolve (a janela curta de 5 min garante isso
   rápido) e o gráfico de budget mostra quanto o incidente consumiu. **Anote o horário: MTTR.**
7. Repita com `FAULT_LATENCY_MS=400` para exercitar o SLO de latência (todas as doações acima de
   300 ms: `DonationServiceLatencyFastBurn` em ~4 min).
8. Opcional, para mostrar o *ticket*: `FAULT_ERROR_RATE=0.05` por ~30 min mostra o burn rate
   subindo devagar e o FastBurn disparando só quando o budget é ameaçado de verdade.

Com o tráfego do teste de carga, o k6 também falha nos thresholds do SLO durante o incidente,
o que serve como evidência adicional no relatório.
