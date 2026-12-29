# SolidaryTech - Execução Local com Docker Compose

Este documento explica como executar o ambiente completo de microsserviços localmente usando Docker Compose.

## Pré-requisitos

- **Docker** >= 24.0
- **Docker Compose** >= 2.20 (plugin `docker compose` ou `docker-compose` standalone)
- **Make** (opcional, para usar os atalhos do Makefile)

## Estrutura dos Serviços

| Serviço | Porta | Descrição |
|---------|-------|-----------|
| `ngo-service` | 8081 | API de ONGs (PostgreSQL) |
| `donation-service` | 8082 | API de Doações (PostgreSQL + SQS) |
| `volunteer-service` | 8083 | API de Voluntários (DynamoDB) |
| `ngo-service-db` | 5442 | PostgreSQL para ONGs |
| `donation-service-db` | 5443 | PostgreSQL para Doações |
| `elasticmq` | 9324/9325 | SQS local (compatível AWS) |
| `dynamodb` | 8000 | DynamoDB local (em memória) |
| `dynamodb-init` | - | Job único para criar tabela no DynamoDB |

## Variáveis de Ambiente

Crie um arquivo `.env` na pasta `docker/` (ou exporte no shell) com:

```bash
# Senhas dos bancos (opcional - têm defaults)
NGO_DB_PASSWORD=sua_senha_segura
DONATION_DB_PASSWORD=sua_senha_segura
```

> **Nota**: Se não definir, usa-se `ngo_service` e `donation_service` como senhas padrão.

## Como Executar

### Opção 1: Docker Compose Direto

```bash
cd code/fiap-phase5/docker

# Subir todos os serviços
docker compose up -d

# Ver logs
docker compose logs -f

# Parar
docker compose down

# Parar e remover volumes (dados dos bancos)
docker compose down -v
```

### Opção 2: Usando Makefile (se existir)

```bash
cd code/fiap-phase5/docker

make up        # Sobe tudo
make logs      # Mostra logs
make down      # Para tudo
make clean     # Para e remove volumes
```

## Verificação de Saúde

Todos os serviços possuem healthchecks. Aguarde alguns segundos após `up -d` e verifique:

```bash
# Status dos containers
docker compose ps

# Healthchecks individuais
docker inspect --format='{{.State.Health.Status}}' ngo-service
docker inspect --format='{{.State.Health.Status}}' donation-service
docker inspect --format='{{.State.Health.Status}}' volunteer-service
```

Quando todos estiverem `healthy`, as APIs estarão disponíveis em:

- **NGO Service**: http://localhost:8081
- **Donation Service**: http://localhost:8082
- **Volunteer Service**: http://localhost:8083

Endpoints de health check:
- `GET /health` em cada serviço

## Acesso aos Bancos de Dados

### PostgreSQL (NGO)
```bash
psql -h localhost -p 5442 -U ngo_service -d ngo_db
# Senha: valor de NGO_DB_PASSWORD ou 'ngo_service'
```

### PostgreSQL (Donation)
```bash
psql -h localhost -p 5443 -U donation_service -d donation_db
# Senha: valor de DONATION_DB_PASSWORD ou 'donation_service'
```

### DynamoDB Local
```bash
# AWS CLI apontando para local
aws dynamodb list-tables --endpoint-url http://localhost:8000 --region us-east-1
```

### ElasticMQ (SQS)
- Interface web: http://localhost:9325
- API: http://localhost:9324

## Troubleshooting

### Porta já em uso
Se houver conflito nas portas (8081, 8082, 8083, 5442, 5443, 8000, 9324, 9325):
```bash
# Verifique o que está usando a porta
lsof -i :8081

# Ou altere as portas no docker-compose.yml (seção ports)
```

### Healthcheck falhando
```bash
# Veja logs do serviço com problema
docker compose logs ngo-service

# Reinicie apenas esse serviço
docker compose restart ngo-service
```

### Limpar tudo e recomeçar
```bash
docker compose down -v
docker compose build --no-cache
docker compose up -d
```

### Permissões de volumes (Linux)
Se houver erro de permissão nos volumes `$HOME/Docker/volumes/`:
```bash
sudo chown -R $USER:$USER $HOME/Docker/volumes
```

## Rede

Todos os serviços comunicam-se pela rede `solidarytech` (subnet `172.16.0.0/24`). Dentro dos containers, use os nomes dos serviços como hostnames (ex: `ngo-service-db:5432`).

## Build das Imagens

As imagens são construídas a partir dos `Dockerfile` em cada microsserviço (`../ms/<service>/Dockerfile`). O `docker compose up` faz o build automaticamente na primeira vez.

Para forçar rebuild:
```bash
docker compose build --no-cache
docker compose up -d
```