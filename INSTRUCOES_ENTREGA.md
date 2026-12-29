# INSTRUCOES DE ENTREGA — HACKATHON SOLIDARYTECH (FASE 5)

Este arquivo analisa o `CHALLENGE.md`, mapeia o que ja esta implementado no repositorio e lista as tarefas que ainda faltam para entregar com nota maxima. Tudo esta em portugues.

> Regra de avaliacao do desafio: nao basta configurar. E preciso evidenciar o funcionamento na pratica (video) e documentar no relatorio PDF. O que nao for claramente demonstrado/documentado sofre deducao direta.

---

## 1. Resumo do desafio (CHALLENGE.md)

A entrega e avaliada em 5 frentes:

| Frente | Requisito | Status no repositorio |
|--------|-----------|-----------------------|
| 0. Fundacao DevOps | Dockerfiles otimizados (3 servicos) + K8s (EKS) | Feito |
| | IaC Terraform: cluster, bancos, mensageria, rede | Feito |
| | CI/CD DevSecOps (testes, SAST/SCA Trivy/Sonar, build imagem) | Feito |
| | GitOps (ArgoCD/FluxCD) | Feito |
| | Observabilidade/APM: Prometheus, Grafana, Loki/OpenTelemetry + APM com Distributed Tracing | Feito (parcial) |
| 1. SRE | >= 2 SLIs (Golden Metrics: latencia, taxa de erros) + SLO para donation-service | Feito (dashboard existe) |
| | Dashboard SRE: SLOs + consumo do Error Budget | Feito (sre-slo-error-budget.json) |
| | MTTR: evidenciar como observacao/automacao reduzem o MTTR | FALTANDO (relatorio) |
| 2. FinOps | Tagging IaC: Project=SolidaryTech, Environment=Production, CostCenter=NGO-Core | Feito (default_tags) - verificar evidencia |
| | Rightsizing: requests/limits baseados em metricas CPU/Memoria | FALTANDO (ajustar + documentar) |
| | Relatorio Forecast: custo mensal + >= 1 recomendacao otimizacao nativa | FALTANDO (relatorio) |
| 3. ITSM/AIOps | AIOps: Watchdog (Datadog) ou Applied Intelligence (New Relic) | FALTANDO (configurar evidenciar) |
| | ITSM: ciclo de vida do incidente (detecao -> Post-Mortem -> comunicacao) | FALTANDO (desenho + relatorio) |
| 4. DR / Multicloud | PCN executivo com RTO e RPO para dados de doacao | FALTANDO (documento) |
| | DR: Opcao A (Velero) ou Opcao B (Warm Standby 1 comando via Terraform) | Parcial (dr.tfvars existe, falta 1 comando + evidencia) |

### Entregaveis obrigatorios
1. Codigo fonte no repositorio (IaC com tags, YAML com limits/requests, pipelines DevSecOps).
2. Video de demonstracao (ate 20 min): pitch executivo (15-20 min) + demo tech.
3. Relatorio de entrega (.PDF): nomes/RMs/usernames, links, e evidencias visuais (SRE, FinOps, Seguranca/DR, ITSM/AIOps).

---

## 2. O que JA esta feito (evidenciar no video/relatorio)

Nao reescreva o que ja funciona. Apenas valide e capture evidencias.

- **Microservicos (3):** `ms/donation-service` (Go), `ms/ngo-service` (Python/Flask), `ms/volunteer-service` (Python/Flask). Cada um com `Dockerfile`, `deploy/values.yaml`, testes.
- **OpenTelemetry / Distributed Tracing:** `ms/donation-service/tracing.go` instrumenta HTTP + DB (PostgreSQL) + SQS com `service.name=donation-service`, exportando OTLP para `alloy.monitoring.svc.cluster.local:4318`. Ja consta nos valores de deploy.
- **Helm chart:** `helm/microservice` com Deployment contendo `resources.limits/requests`, probes (startup/liveness/readiness), HPA, KEDA (SQS), annotations Prometheus. Manifesto YAML com limits/requests ja presente.
- **GitOps:** `gitops/{donation,ngo,volunteer}-service.yaml` (ArgoCD Applications) apontando para `helm/microservice` com `valueFiles` dos `deploy/values.yaml`. ArgoCD instalado em `eks/services/argo-cd`.
- **IaC Terraform:** modulos `network`, `eks`, `rds`, `sqs`, `dynamodb`, `ecr`, `ec2`. Ambientes `dev`, `prd`, `dr` (tfvars). `eks_capacity_type = "SPOT"` (otimizacao de custo ja presente).
- **Tagging FinOps:** `terraform/provider.tf` define `default_tags` com `Project="SolidaryTech"`, `Environment`, `CostCenter="NGO-Core"`, `ManagedBy="Terraform"`. Aproveita todos recursos AWS suportados.
- **Pipelines CI/CD:** `.github/workflows/{microservice,terraform,gitops,helm,monitoring,cluster-services}.yml`.
- **Observabilidade:** `eks/monitoring-stack/{prometheus,grafana,loki,tempo,alloy,newrelic}` com valores e dashboards Grafana.
- **Dashboard SRE:** `eks/monitoring-stack/grafana/dashboards/sre-slo-error-budget.json` com:
  - SLI Disponibilidade donation-service (SLO 99.9%)
  - SLI Latencia p95 (SLO < 300ms)
  - Error Budget restante (SLO 99.9% / 30d)
  - Trafego (RPS) e erros 5xx, latencia p95 por servico.

---

## 3. Tarefas que ainda faltam (pendentes)

Prioridade alta primeiro.

### Tarefa A — SRE: evidenciar reducao de MTTR
**O que fazer:** Escrever no relatorio PDF (secao SRE) como o stack de observabilidade (Prometheus + Grafana alertas, Loki logs, Tempo traces, New Relic APM) e as automacoes de resposta (webhook do Alertmanager -> github-webhook -> workflow de restart via `workflow dispatch`) ajudam a reduzir ativamente o MTTR. Cite: detecao precoce via alerta de 5xx > 5%, rastreamento distribuido isolando o serviço lento, e restart automatizado.
**Evidencia:** print da regra de alerta Grafana (ja existe no TODO.md), print do contact point (webhook/PagerDuty/Slack), print do workflow de dispatch, e um exemplo de tempo estimado de detecao vs. recuperacao.

### Tarefa B — FinOps: tagging evidencia + rightsizing + forecast
1. **Evidenciar tags:** rode `terraform plan -var-file=environment/prd.tfvars` e capture saida mostrando que recursos recebem `Project=SolidaryTech`, `Environment=Production`, `CostCenter=NGO-Core`. Em alternativa, capture print do console AWS de um recurso (ex: VPC/EKS/RDS) com as tags.
2. **Rightsizing:** analise metricas CPU/Memoria do Kubernetes (metrics-server/kube-state-metrics ja instalados via EKS addons) e ajuste `requests`/`limits` nos `ms/*/deploy/values.yaml` com base no uso real. Documente antes/depois no relatorio (secao FinOps).
3. **Forecast:** crie uma projecao de custo mensal da arquitetura (EKS nodes t3.large SPOT, RDS db.t3.micro, NAT Gateway, ECR, SQS, DynamoDB) e indique pelo menos uma recomendacao pratica de otimizacao nativa de nuvem (ex: instancias SPOT já usadas, Reserved Instances/Savings Plans para RDS, lifecycle policy S3, desligar node group fora de horario). Inclua na secao FinOps do PDF.

### Tarefa C — ITSM/AIOps: AIOps ativado + ciclo de vida do incidente
1. **AIOps:** ative a funcionalidade de IA da ferramenta de APM. Como o repositorio ja tem New Relic (`newrelic/values.yaml`, `NEW_RELIC_LICENSE_KEY`), configure o **New Relic Applied Intelligence** para deteccao automatica de anomalias comportamentais (baseline de erros/latencia). Se preferir Datadog, ative o Watchdog. Capture print da política de anomalia/condicao ativada.
2. **ITSM:** desenhe o ciclo de vida de um incidente da SolidaryTech: Detecao (AIOps/alerta Grafana) -> Notificacao (contact point: webhook/PagerDuty/Slack) -> Triagem -> Mitigacao (restart via workflow dispatch / rollback ArgoCD) -> Resolucao -> Post-Mortem -> Comunicacao aos stakeholders (ONGs). Inclua o desenho (imagem/mermaid) na secao ITSM/AIOps do PDF.

### Tarefa D — DR / Multicloud: PCN + estrategia de backup/DR
1. **PCN:** escreva o documento executivo de Plano de Continuidade de Negocio. Defina valores criticos:
   - RTO (Recovery Time Objective) para dados de doacao (ex: <= 1 hora).
   - RPO (Recovery Point Objective) para dados de doacao (ex: <= 15 min / ponto de recuperacao).
   Inclua na secao Seguranca e DR do PDF.
2. **DR pratica (escolha UMA opcao, ou ambas para maximizar nota):**
   - **Opcao A (Velero):** instale o Velero no EKS para backup de estado do cluster (manifestos e volumes) para bucket S3 externo. Demonstre backup/restore. Necessario para a demo tech.
   - **Opcao B (Warm Standby):** use o `terraform/environment/dr.tfvars` (regiao `us-west-2`, cluster `eks-dr-solidary`) para levantar um ambiente espelho com **1 comando**. Crie um script (ex: `scripts/deploy-dr.sh`) que rode `terraform apply -var-file=environment/dr.tfvars -auto-approve`. Evidencie no video.
   Como `dr.tfvars` ja existe, foque em criar o script de 1 comando e capturar `terraform plan/apply` da regiao secundaria.

### Tarefa E — Video de demonstracao (ate 20 min)
Grave um video com duas partes:
- **Pitch executivo (15-20 min):** arquitetura, PCN, estrategias financeiras (FinOps tags, rightsizing, forecast), vendendo a viabilidade para a diretoria da ONG.
- **Demo tech (Fundacao + Hackathon):**
  - Pipelines CI/CD rodando + deploy no cluster via ArgoCD.
  - Terraform rodando (ou evidencia de criacao de recursos baseada em tags).
  - Rastreabilidade no APM (Traces) e alertas configurados.
  - Dashboard SRE com Golden Metrics e SLOs calculados.
  - Sistema de Backup/DR em acao (Velero ou modulos Terraform prontos para regiao secundaria).

### Tarefa F — Relatorio de entrega (.PDF)
Inclua:
- Nomes, RMs e usernames do time.
- Links do repositorio de codigo e do video.
- **Evidencias visuais (obrigatorias):**
  - SRE: definicao formal de SLI, SLO e SLA do serviço de doacoes.
  - FinOps: analise de custos mensais (Forecast) e evidencias das tags aplicadas.
  - Seguranca e DR: documento PCN (com RPO e RTO) + explicacao da estrategia de Disaster Recovery.
  - ITSM/AIOps: desenho do ciclo de vida de incidentes.

---

## 4. Como executar cada tarefa (passo a passo)

### 4.1 Validar e aplicar Terraform (dev / prd / dr)
```bash
cd terraform
terraform init

# Dev
terraform plan -var-file=environment/dev.tfvars
terraform apply -var-file=environment/dev.tfvars -auto-approve

# Producao (principal)
terraform plan -var-file=environment/prd.tfvars
terraform apply -var-file=environment/prd.tfvars -auto-approve

# DR / Warm Standby (regiao secundaria us-west-2) - 1 comando
terraform plan -var-file=environment/dr.tfvars
terraform apply -var-file=environment/dr.tfvars -auto-approve
```
Crie `scripts/deploy-dr.sh` contendo o `apply -var-file=environment/dr.tfvars -auto-approve` para cumprir "1 comando" da Opcao B.

### 4.2 Conectar no cluster EKS
```bash
aws eks update-kubeconfig --region us-east-1 --name eks-prd-solidary
kubectl get nodes
kubectl get pods -n application
```

### 4.3 Fazer deploy via ArgoCD (GitOps)
```bash
# Obter senha admin do ArgoCD
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d

# Adicionar repo (se ainda nao estiver)
argocd repo add https://github.com/rmvinicius/fiap-phase5.git \
  --username <seu-usuario> --password <token> --upsert

# Aplicar Applications
kubectl apply -f gitops/
# Sincronizar no ArgoCD UI ou via CLI:
argocd app sync donation-service
argocd app sync ngo-service
argocd app sync volunteer-service
```

### 4.4 Build e push de imagens (ECR)
O workflow `.github/workflows/microservice.yml` ja faz build/push. Para rodar local:
```bash
cd ms/donation-service
docker build -t $ECR_URL/donation-service:$(git rev-parse --short HEAD) .
docker push $ECR_URL/donation-service:$(git rev-parse --short HEAD)
```
Repetir para `ngo-service` e `volunteer-service`. Atualize `image.tag` nos `deploy/values.yaml` se necessario.

### 4.5 Rodar testes
```bash
# Go (donation-service)
cd ms/donation-service && go test ./...

# Python (ngo-service / volunteer-service)
cd ms/ngo-service && pip install -r requirements-dev.txt && pytest
cd ms/volunteer-service && pip install -r requirements-dev.txt && pytest
```

### 4.6 Verificar SAST/SCA no pipeline
Confirme que `.github/workflows/microservice.yml` e `terraform.yml` incluem:
- Trivy (imagem e filesystem) ou SonarCloud.
- Se nao houver, adicione um passo de `trivy image` e `trivy fs` no workflow e gere um relatorio de seguranca para anexar como evidencia.

---

## 5. Checklist final de entrega

Marque ao concluir:

Código fonte (repositorio)
- [ ] Dockerfiles otimizados para os 3 serviços
- [ ] Manifestos YAML (helm) com limits/requests (rightsizing ajustado)
- [ ] IaC Terraform completo com tags FinOps (Project, Environment, CostCenter)
- [ ] Pipelines CI/CD com DevSecOps (testes + Trivy/Sonar + build imagem)
- [ ] GitOps ArgoCD configurado e sincronizado

Video (ate 20 min)
- [ ] Pitch executivo (15-20 min): arquitetura, PCN, estrategias financeiras
- [ ] Demo tech: pipelines CI/CD + deploy ArgoCD
- [ ] Demo tech: Terraform rodando / recursos criados com tags
- [ ] Demo tech: APM traces + alertas configurados
- [ ] Demo tech: Dashboard SRE (Golden Metrics + SLOs)
- [ ] Demo tech: Backup/DR em acao (Velero ou modulos DR prontos)

Relatorio PDF
- [ ] Nomes, RMs e usernames
- [ ] Links repositorio + video
- [ ] SRE: SLI, SLO, SLA do donation-service
- [ ] FinOps: Forecast mensal + evidencias das tags
- [ ] Seguranca/DR: PCN (RPO/RTO) + estrategia DR
- [ ] ITSM/AIOps: ciclo de vida do incidente
- [ ] MTTR: como observabilidade/automacao reduzem o MTTR

---

## 6. Comandos uteis resumidos

```bash
# Raiz do projeto
cd /home/vinicius/Documents/code/fiap-phase5

# Terraform init/plano/aplica (ambiente prd)
cd terraform && terraform init && terraform plan -var-file=environment/prd.tfvars

# DR com 1 comando
terraform apply -var-file=environment/dr.tfvars -auto-approve

# K8s
aws eks update-kubeconfig --region us-east-1 --name eks-prd-solidary
kubectl get pods -n application

# ArgoCD apps
kubectl apply -f gitops/
argocd app sync donation-service

# Testes
cd ms/donation-service && go test ./...
cd ../ngo-service && pytest
```

Boa entrega. Foque em **evidenciar o funcionamento na pratica** (video) e **documentar com prints** no relatorio PDF, pois é o que gera pontos segundo a regra de avaliacao.
