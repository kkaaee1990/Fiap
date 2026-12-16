# Pendências

## Etapa 0 — Fundação DevOps (configuração no GitHub/AWS)

- [ ] Revogar a chave do New Relic que ficou exposta no histórico do repositório de origem e cadastrar a nova em `NEW_RELIC_LICENSE_KEY`
- [ ] Criar o bucket do Terraform state e cadastrar `TF_STATE_BUCKET`
- [ ] Cadastrar os secrets: `AWS_*_PRD`, `EKS_CLUSTER_NAME_PRD`, `RDS_PASSWORD_{NGO,DONATION,GRAFANA}_DB`, `GH_RUNNER_PAT`
- [ ] `apply` do Terraform em `dev` e conferir o runner **Idle** em Settings → Actions → Runners
- [ ] Cadastrar `NGO_DATABASE_URL`, `DONATION_DATABASE_URL` (e opcionalmente `GRAFANA_ADMIN_PASSWORD`)
- [ ] Rodar Install Argo CD, Install Monitoring Stack e Install New Relic
- [ ] Primeiro push em `ms/**` na `main` para publicar as imagens `v1.0.0`

## Fase 5 — Hackathon

- [x] **SRE**: SLIs/SLOs/SLA do `donation-service`, política de Error Budget, alertas de burn rate e runbooks ([docs/sre](docs/sre/README.md))
- [ ] **SRE**: rodar o game day no cluster (k6 + injeção de falhas) e capturar evidências: dashboard, alerta disparando, MTTD/MTTR
- [ ] **FinOps**: rightsizing com métricas reais (`k8s/*/deployment.yaml`), forecast mensal e recomendação (ex.: desligar o Redis)
- [ ] **AIOps**: ativar Applied Intelligence / detecção de anomalias no New Relic
- [ ] **ITSM**: desenhar o ciclo de vida do incidente (detecção → post-mortem → comunicação)
- [ ] **DR**: PCN com RTO/RPO; escolher Velero (opção A) ou o ambiente `dr` do Terraform (opção B) e demonstrar
- [ ] Relatório PDF e vídeo (até 20 min)
