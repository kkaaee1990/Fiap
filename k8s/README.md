# Manifestos Kubernetes (GitOps)

Cada pasta é um **Kustomize** de um microsserviço, sincronizado pelo **Argo CD** no namespace `application`.
Não existe `kubectl apply` manual nem no pipeline: o Git é a fonte da verdade.

```
k8s/
├── ngo-service/        Deployment · Service · ConfigMap (config.env) · HPA
├── donation-service/   Deployment · Service · ConfigMap (config.env) · HPA · PDB   (hot path)
├── volunteer-service/  Deployment · Service · ConfigMap (config.env) · HPA
└── load-test/          Job k6 (aplicado manualmente, fora do Argo CD) — ver docs/sre
argocd/
├── values.yaml         Helm do Argo CD (instalado por .github/workflows/argocd.yml)
├── root-app.yaml       App of Apps — aponta para argocd/apps/
└── apps/               Namespace, AppProject "solidarytech" e 1 Application por serviço
```

## Fluxo CI → Git → Argo CD

1. Push na `main` alterando `ms/<serviço>/**` dispara `microservice.yml`.
2. Testes, SAST, Trivy, build e push da imagem `vX.Y.Z` no ECR (`template-image.yml`).
3. O job **🐙 GitOps** grava a nova tag em `k8s/<serviço>/kustomization.yaml` (commit `chore(gitops): … [skip ci]`).
4. O Argo CD detecta o commit (até 60s) e faz o rolling update (`maxUnavailable: 0`).
5. `selfHeal: true` desfaz qualquer alteração manual no cluster; `prune: true` remove o que sair do Git.

## Configuração (ConfigMap)

As variáveis de cada serviço ficam em `k8s/<serviço>/config.env` e viram o ConfigMap
`<serviço>-config-<hash>` via `configMapGenerator`. Como o nome muda a cada alteração, **um commit
no `config.env` dispara o rollout dos pods automaticamente**, sem `kubectl rollout restart`.
O `donation-service` também tem as chaves de injeção de falhas (`FAULT_ERROR_RATE`, `FAULT_LATENCY_MS`),
usadas no game day de SRE ([docs/sre](../docs/sre/README.md#8-game-day--demonstração-do-ciclo-completo-vídeo)).

## Rightsizing (valores iniciais — Fase 5 / FinOps)

| Serviço | requests (CPU / mem) | limits (CPU / mem) | HPA (min–máx) |
|---|---|---|---|
| ngo-service (Python, 2 workers) | 100m / 128Mi | 500m / 256Mi | 1–3 |
| donation-service (Go) | 50m / 64Mi | 300m / 128Mi | **2–6** |
| volunteer-service (Python, 2 workers) | 100m / 128Mi | 500m / 256Mi | 1–3 |

O HPA escala por CPU (70%) e memória (80%). Ajuste os valores a partir das métricas reais
(`kubectl top pods -n application` ou dashboard *Services Metrics*) e faça commit: o Argo CD aplica.

## Segurança

- Pods sem root, raiz do sistema de arquivos somente leitura, `drop: ALL`, `seccomp: RuntimeDefault`.
- Namespace com Pod Security Admission (`enforce: baseline`, `warn/audit: restricted`).
- AppProject restrito ao namespace `application` e a 6 tipos de recurso.
- `DATABASE_URL` **não** fica no Git: o workflow `argocd.yml` cria `ngo-service-secrets` e
  `donation-service-secrets` a partir dos GitHub Secrets `NGO_DATABASE_URL` e `DONATION_DATABASE_URL`.
- SQS e DynamoDB usam a role dos nós (LabRole do AWS Academy); não há chave AWS nos pods.

## Primeira instalação

1. Cadastre os GitHub Secrets: `AWS_*_PRD`, `EKS_CLUSTER_NAME_PRD`, `NGO_DATABASE_URL`, `DONATION_DATABASE_URL`
   (formato `postgres://usuario:senha@<endpoint-rds>:5432/ngo_db`).
2. Rode **🐙 Install Argo CD (GitOps)** (Actions → Run workflow). Requer o runner self-hosted `[self-hosted, eks, private]`,
   pois o endpoint do EKS é privado.
3. Acesse a UI:
   ```bash
   kubectl -n argocd port-forward svc/argocd-server 8080:80
   kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
   ```
4. A tag inicial nos manifestos é `v1.0.0`: ela só existe no ECR depois do primeiro push da `main` com os secrets AWS cadastrados.
