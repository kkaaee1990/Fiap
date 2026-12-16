# SolidaryTech — Hackathon Fase 5 (FIAP POSTECH · DCLT)

Plataforma de microsserviços que conecta ONGs a doadores e voluntários, operada com práticas de
**DevOps, SRE, FinOps, Segurança e ITSM/AIOps** na AWS.

| Serviço | Linguagem | Dados | Porta | Papel |
|---|---|---|---|---|
| `ngo-service` | Python / Flask | PostgreSQL (`ngo_db`) | 8081 | Cadastro de ONGs |
| `donation-service` | Go | PostgreSQL (`donations_db`) + SQS | 8082 | **Hot path**: processamento de doações |
| `volunteer-service` | Python / Flask | DynamoDB (`SolidaryTechVolunteers`) | 8083 | Inscrição de voluntários |

## Arquitetura

```
 GitHub ──push──▶ GitHub Actions ──▶ testes · SAST · Trivy · build ──▶ Amazon ECR
   ▲                    │
   │                    └─ job GitOps grava a nova tag em k8s/<serviço>
   │
 Argo CD (no EKS) ◀── observa o Git (App of Apps) ──▶ deploy no namespace "application"

 VPC (Terraform) ─ EKS (nós SPOT) ─ RDS PostgreSQL ×3 ─ SQS + DLQ ─ DynamoDB ─ ECR ─ runner self-hosted
 Observabilidade: Prometheus · Grafana · Loki · Tempo · Alloy (OTLP) · New Relic (APM / Distributed Tracing)
```

## Estrutura do repositório

| Pasta | Conteúdo | Documentação |
|---|---|---|
| `ms/` | Código dos 3 microsserviços, Dockerfiles multi-stage, testes | [`ms/README.md`](ms/README.md) |
| `docker/` | docker-compose para rodar tudo localmente (Postgres, ElasticMQ, DynamoDB local) | [`docker/README.md`](docker/README.md) |
| `terraform/` | IaC de toda a AWS, com tags FinOps, ambientes `dev` e `dr` (us-west-2) | [`terraform/README.md`](terraform/README.md) |
| `k8s/` | Manifestos Kustomize (Deployment, Service, ConfigMap, HPA, PDB) | [`k8s/README.md`](k8s/README.md) |
| `argocd/` | Instalação do Argo CD, AppProject e Applications (GitOps) | [`k8s/README.md`](k8s/README.md) |
| `eks/` | Stack de observabilidade (Helm values, regras de SLO e dashboards do Grafana) | [`eks/README-OBSERVABILITY.md`](eks/README-OBSERVABILITY.md) |
| `docs/sre/` | SLIs, SLOs, SLA, política de Error Budget, alertas, MTTR e runbooks | [`docs/sre/README.md`](docs/sre/README.md) |
| `scripts/` | Versionamento semântico e testes de fumaça | — |
| `.github/workflows/` | Pipelines de CI/CD, DevSecOps, Terraform, GitOps e instalação da stack | ver abaixo |

## Pipelines (GitHub Actions)

| Workflow | Dispara em | O que faz |
|---|---|---|
| 📦 Micro service | `ms/**` | Lint, testes, SAST (gosec/bandit), Trivy (fs e imagem), hadolint, build, push no ECR e **atualização GitOps** |
| 🧩 Compose smoke test | `ms/**`, `docker/**` | Sobe o docker-compose e valida as APIs, as métricas e o evento no SQS |
| ✅ GitOps · Validação | `k8s/**`, `argocd/**` | `kustomize build` + kubeconform + `trivy config` |
| 📈 Observabilidade · Validação | `eks/prometheus/**`, `eks/grafana/**` | promtool (check + testes das regras de SLO), amtool e JSON dos dashboards |
| Terraform Pipeline | `terraform/**` | fmt, Trivy IaC, validate, plan; apply/destroy manuais com aprovação |
| 🐙 Install Argo CD | manual / `argocd/values.yaml` | Instala o Argo CD e registra o App of Apps |
| 🔧 Install Monitoring Stack | `eks/**` | Prometheus, Grafana, Loki, Alloy e Tempo |
| 🔧 Install New Relic | `eks/newrelic/**` | Bundle Kubernetes do New Relic |

Workflows que acessam o cluster rodam no **runner self-hosted** dentro da VPC (o endpoint do EKS é privado).
Todas as actions são fixadas por SHA e atualizadas pelo Dependabot.

## Rodando localmente

```bash
docker compose -f docker/docker-compose.yml up -d --build --wait
./scripts/smoke-test.sh          # Windows: .\scripts\testar-local.ps1
docker compose -f docker/docker-compose.yml down -v
```

## Primeira implantação na AWS (AWS Academy)

1. Crie o bucket S3 do Terraform state e cadastre os secrets e variables listados em
   [`terraform/README.md`](terraform/README.md#github-actions-cadastrar-variáveis-e-secrets).
2. **Terraform Pipeline → apply (`dev`)**: cria a rede, o EKS, os bancos, as filas, o ECR e o runner.
3. Cadastre `NGO_DATABASE_URL` e `DONATION_DATABASE_URL` com os endpoints do output `database_addresses`.
4. **Install Argo CD**, depois **Install Monitoring Stack** e **Install New Relic**.
5. Faça um push em `ms/**` na `main`: a imagem vai para o ECR e o Argo CD faz o deploy.

## Equipe

| Nome | RM | GitHub |
|---|---|---|
| _preencher_ | _RM_ | _usuário_ |
