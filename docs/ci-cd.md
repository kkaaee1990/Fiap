# Contêineres, docker-compose e CI/CD

## 1. Validação local (docker-compose)

**Windows (PowerShell, com Docker Desktop aberto):**

```powershell
.\scripts\testar-local.ps1          # sobe o compose, roda o teste de fumaça e derruba tudo
.\scripts\testar-local.ps1 -Manter  # idem, mas mantém o ambiente no ar
```

Se o PowerShell bloquear scripts: `powershell -ExecutionPolicy Bypass -File .\scripts\testar-local.ps1`.

**Linux, macOS ou Git Bash/WSL:**

```bash
docker compose up -d --build --wait   # sobe os 3 serviços e as dependências locais
./scripts/smoke-test.sh               # health, conteúdo das respostas e evento no SQS
docker compose down -v
```

| Contêiner | Porta | Papel |
|---|---|---|
| `ngo-service` | 8081 | API de ONGs (PostgreSQL `ngo-db`) |
| `donation-service` | 8082 | API de doações (PostgreSQL `donation-db` + fila SQS) |
| `volunteer-service` | 8083 | API de voluntários (DynamoDB) |
| `elasticmq` | 9324 | SQS local; fila `solidarytech-donations` |
| `dynamodb` / `dynamodb-init` | 8000 | DynamoDB Local; a tabela `SolidaryTechVolunteers` é criada na subida |

As senhas locais podem ser trocadas copiando `.env.example` para `.env`.
Os serviços falam com a AWS local por `AWS_ENDPOINT_URL_SQS` e `AWS_ENDPOINT_URL_DYNAMODB`,
variáveis padrão dos SDKs; o código não precisa mudar entre o local e a AWS.

## 2. Workflows

| Arquivo | Função |
|---|---|
| `microservice.yml` | Orquestrador: detecta o que mudou, resolve o ambiente e chama o template do serviço |
| `template-python.yml` | ruff, pytest, bandit e Trivy (código) para `ngo-service` e `volunteer-service` |
| `template-go.yml` | golangci-lint, `go test`, gosec e Trivy (código) para `donation-service` |
| `template-image.yml` | Auto-version, hadolint, build, Trivy (imagem), push no ECR e tag Git |

```
mudança em <serviço>/ → qualidade (lint, testes, SAST, SCA) → versão → build → Trivy na imagem → ECR → tag Git
```

| Evento | Ambiente | Publica no ECR | Tag da imagem |
|---|---|---|---|
| PR para `develop`/`staging`/`main` | pela branch de destino | não | só build local |
| Push em `develop` | DEV | sim | `v1.2.0-dev.<run>` |
| Push em `staging` | STG | sim | `v1.2.0-stg.<run>` |
| Push em `main` | PRD | sim | `v1.2.0` + tag Git `<serviço>/v1.2.0` |
| Execução manual | escolhido | somente em `develop`/`staging`/`main` | conforme acima |

Achados `HIGH`/`CRITICAL` do Trivy com correção disponível interrompem o pipeline antes do push.

### Auto-version

`.github/scripts/next-version.sh` calcula a versão de cada serviço pelas tags `<serviço>/vX.Y.Z`
e pelos commits que alteraram a pasta do serviço (Conventional Commits):

| Commit | Efeito |
|---|---|
| `feat!:` ou `BREAKING CHANGE` no corpo | major |
| `feat:` | minor |
| qualquer outro (`fix:`, `chore:`…) | patch |

A primeira versão é `1.0.0`. Reexecutar um commit já versionado devolve a mesma versão.

### Pré-requisitos

1. **Repositórios no ECR** com o mesmo nome do serviço (`ngo-service`, `donation-service`,
   `volunteer-service`), criados pelo Terraform com as tags de FinOps. O pipeline não os cria.
2. **Secrets** (Settings → Secrets and variables → Actions), um conjunto por ambiente usado:
   `AWS_ACCESS_KEY_ID_<ENV>`, `AWS_SECRET_ACCESS_KEY_<ENV>` e `AWS_SESSION_TOKEN_<ENV>`,
   com `<ENV>` = `DEV`, `STG` ou `PRD`. Com uma única conta AWS, repita as mesmas credenciais.
3. Em *Settings → Actions → General*, permitir que workflows tenham **leitura e escrita**
   (necessário para criar as tags de versão).

## 3. go.sum

O código original não traz `go.sum`; por isso o Dockerfile e o pipeline executam `go mod tidy`.
Para builds reproduzíveis, rode `go mod tidy` em `donation-service`, versione `go.mod` e `go.sum`
e troque, no `Dockerfile`, o trecho de build por `COPY go.mod go.sum ./` + `RUN go mod download`
+ `COPY *.go ./`.
