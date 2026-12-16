# Runbook — `donation-service` fora do ar / pods reiniciando

**Alertas:** `DonationServiceDown` (critical) e `ApplicationPodCrashLooping` (warning)

## Impacto
`DonationServiceDown`: **nenhuma** doação é processada. É o pior cenário: consome ~2,3% do budget mensal por minuto. Acione o SEV1 do SLA.

## 1. Diagnosticar (comece pelo cluster)
```bash
kubectl -n application get pods -l app.kubernetes.io/name=donation-service -o wide
kubectl -n application describe pod <pod>         # Events: ImagePullBackOff? OOMKilled? Probe falhando?
kubectl -n application logs <pod> --previous      # log do container que caiu
kubectl -n argocd get applications                # o app está Synced/Healthy?
```
| Sintoma | Causa provável |
|---|---|
| `ImagePullBackOff` | Tag inexistente no ECR (o job GitOps gravou uma tag que não foi publicada) ou credencial do ECR |
| `CrashLoopBackOff` + "DATABASE_URL é obrigatória" ou "Erro ao conectar" | Secret `donation-service-secrets` ausente ou errado, ou RDS inacessível |
| `OOMKilled` | `limits.memory` baixo demais |
| Pods `Pending` | Nós insuficientes (SPOT interrompido, node group no mínimo) |
| Pods `Running`, mas alvo `up=0` | Anotação de scrape ou porta errada, ou o Prometheus fora do ar (veja se os outros serviços também caíram) |

## 2. Mitigar
- **Deploy quebrado:** `git revert` do commit `chore(gitops): donation-service → vX` e push. O Argo CD volta para a imagem anterior.
- **Secret:** re-execute o workflow **Install Argo CD**, que recria os Secrets a partir dos GitHub Secrets.
- **Capacidade:** confira o node group no console EKS; se necessário, ajuste `eks_node_groups` no Terraform.

## 3. Encerrar
Post-mortem **obrigatório** (SEV1). Registre MTTD, MTTR e o budget consumido.
