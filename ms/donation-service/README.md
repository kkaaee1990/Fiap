# Donation Service - SolidaryTech

Microsserviço responsável pelo registro e consulta de doações feitas às ONGs da plataforma SolidaryTech, com integração ao AWS SQS para envio de eventos de notificação.

## Visão Geral

O `donation-service` expõe uma API REST para criar doações (associando a uma ONG, valor e nome do doador) e listar todas as doações cadastradas. Após salvar uma doação com status `APPROVED`, o serviço despacha um evento para uma fila SQS (local compatível com a AWS via ElasticMQ em ambiente de desenvolvimento).

Os dados são persistidos em um banco PostgreSQL dedicado.

## Tecnologias

| Item | Versão / Detalhe |
|------|------------------|
| Linguagem | Go 1.27 |
| Framework | `net/http` (biblioteca padrão) |
| Driver PostgreSQL | `pgx` v5.13.0 |
| AWS SDK | `aws-sdk-go-v2` v1.48.2 (+ SQS v1.53.2) |
| Variáveis de ambiente | `godotenv` v1.5.1 |
| Porta | 8082 |

## Endpoints

| Método | Caminho | Descrição | Body de requisição | Resposta de sucesso |
|--------|---------|-----------|--------------------|---------------------|
| `GET` | `/health` | Health check do serviço | - | `{"status": "ok", "service": "donation-service"}` |
| `POST` | `/donations` | Registra uma nova doação | `{"ngo_id", "amount", "donor_name"}` | `201` com o objeto da doação criada |
| `GET` | `/donations` | Lista todas as doações cadastradas | - | `200` com lista de doações |

### Exemplo - Registrar Doação

```bash
curl -X POST http://localhost:8082/donations \
  -H "Content-Type: application/json" \
  -d '{"ngo_id":1,"amount":150.00,"donor_name":"João Silva"}'
```

Resposta (exemplo):
```json
{"id":1,"ngo_id":1,"amount":150,"donor_name":"João Silva","status":"APPROVED","created_at":"2026-...Z"}
```

> O campo `status` é preenchido automaticamente como `APPROVED` (simulação de gateway de pagamento). O campo `created_at` é gerado pelo banco.

### Exemplo - Listar Doações

```bash
curl http://localhost:8082/donations
```

## Banco de Dados

Tabela criada automaticamente pelo script `db/init.sql`:

```sql
CREATE TABLE IF NOT EXISTS donations (
    id SERIAL PRIMARY KEY,
    ngo_id INT NOT NULL,
    amount NUMERIC(10, 2) NOT NULL,
    donor_name VARCHAR(100) NOT NULL,
    status VARCHAR(20) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
```

## Integração com SQS

Após inserir a doação no banco, o serviço envia uma mensagem para a fila configurada em `AWS_SQS_URL` de forma assíncrona (goroutine), sem bloquear a resposta HTTP.

O payload enviado é o objeto da doação serializado em JSON.

## Variáveis de Ambiente

Crie um arquivo `.env` na raiz do serviço (exemplo em `.env`):

```env
PORT=8082
DATABASE_URL="postgres://SEU_USUARIO:SUA_SENHA@localhost:5432/donation_db"

AWS_REGION="us-east-1"
AWS_SQS_URL="SUA_URL_DA_FILA_SQS"
AWS_ENDPOINT_URL_SQS="http://elasticmq:9324"   # definido no docker-compose
AWS_ACCESS_KEY_ID="local"
AWS_SECRET_ACCESS_KEY="local"
```

| Variável | Obrigatório | Padrão | Descrição |
|----------|-------------|--------|-----------|
| `PORT` | Não | `8082` | Porta que o serviço escuta |
| `DATABASE_URL` | Sim | - | String de conexão PostgreSQL |
| `AWS_SQS_URL` | Não | - | URL da fila SQS (se vazia, SQS é desabilitado) |
| `AWS_REGION` | Não | - | Região AWS |
| `AWS_ENDPOINT_URL_SQS` | Não | - | Endpoint customizado (ex: ElasticMQ local) |
| `AWS_ACCESS_KEY_ID` | Não | `local` | Credencial AWS (local em dev) |
| `AWS_SECRET_ACCESS_KEY` | Não | `local` | Credencial AWS (local em dev) |

## Como Executar (isolado)

```bash
cd code/fiap-phase5/ms/donation-service

# Baixar dependências
go mod download

# Configurar variáveis de ambiente
export $(cat .env | xargs)

# Rodar em desenvolvimento
go run main.go

# Ou construir binário
go build -o donation-service .
./donation-service
```

## Como Executar (Docker Compose)

O serviço é orquestrado junto com os demais microsserviços pelo `docker-compose.yml` em `code/fiap-phase5/docker/`.

```bash
cd code/fiap-phase5/docker
docker compose up -d donation-service donation-service-db elasticmq
```

O container expõe a porta `8082` e depende do `donation-service-db` estar `healthy` e do `elasticmq` ter started.

## Testes

O serviço inclui testes de unidade em `main_test.go` que não dependem de banco nem AWS:

```bash
go test ./...
```

Os testes cobrem: health, payload inválido, método não permitido, rota inexistente e a função de probe de healthcheck.

## Swagger / Documentação da API

Não há um arquivo OpenAPI/Swagger formal neste repositório. Os endpoints estão documentados acima na seção "Endpoints".

## Estrutura de Pastas

```
donation-service/
├── main.go             # Aplicação Go (servidor HTTP + rotas + handlers + SQS)
├── go.mod              # Módulo e dependências Go
├── go.sum              # Checksums das dependências
├── Dockerfile          # Imagem multi-stage (build em golang:1.27-alpine, runtime em alpine)
├── .env                # Variáveis de ambiente (local)
├── main_test.go        # Testes de unidade
├── db/
│   └── init.sql        # Script de inicialização do banco (schema)
```

## Observações

- O healthcheck do Docker executa o próprio binário com o argumento `healthcheck`, que faz uma requisição HTTP interna para `/health` (a imagem runtime é `alpine` sem `curl`).
- O Dockerfile executa o container como usuário não-root (`donation-service`, uid 10001).
- O envio de evento SQS é feito em uma goroutine separada (`go a.sendNotificationEvent(d)`), então falhas no SQS não impedem o registro da doação.
- O servidor configura timeouts de leitura/escrita/inatividade para proteção contra conexões lentas.