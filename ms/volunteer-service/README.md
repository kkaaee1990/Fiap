# Volunteer Service - SolidaryTech

Microsserviço responsável pelo cadastro e consulta de voluntários vinculados a ONGs da plataforma SolidaryTech, utilizando DynamoDB como banco de dados NoSQL.

## Visão Geral

O `volunteer-service` expõe uma API REST para cadastrar voluntários (nome, email e ID da ONG vinculada) e listar voluntários filtrados por ONG. Os dados são persistidos em uma tabela DynamoDB (local via DynamoDB Local em ambiente de desenvolvimento).

## Tecnologias

| Item | Versão / Detalhe |
|------|------------------|
| Linguagem | Python 3.13 |
| Framework | Flask 3.1.3 |
| Servidor WSGI | Gunicorn 27.0.1 |
| Banco de dados | DynamoDB Local (boto3 1.44.13) |
| Variáveis de ambiente | `python-dotenv` 1.2.4 |
| Porta | 8083 |

## Endpoints

| Método | Caminho | Descrição | Body de requisição | Resposta de sucesso |
|--------|---------|-----------|--------------------|---------------------|
| `GET` | `/health` | Health check do serviço | - | `{"status": "ok", "service": "volunteer-service"}` |
| `POST` | `/volunteers` | Cadastra um novo voluntário | `{"name", "email", "ngo_id"}` | `201` com o objeto do voluntário criado |
| `GET` | `/volunteers/<ngo_id>` | Lista voluntários de uma ONG | - | `200` com lista de voluntários |

### Exemplo - Cadastrar Voluntário

```bash
curl -X POST http://localhost:8083/volunteers \
  -H "Content-Type: application/json" \
  -d '{"name":"Maria Souza","email":"maria@email.com","ngo_id":1}'
```

Resposta (exemplo):
```json
{"volunteer_id":"550e8400-e29b-41d4-a716-446655440000","name":"Maria Souza","email":"maria@email.com","ngo_id":1,"registered_at":"1734355200"}
```

> O campo `volunteer_id` é um UUID gerado automaticamente. O `registered_at` é um timestamp Unix (inteiro).

### Exemplo - Listar Voluntários por ONG

```bash
curl http://localhost:8083/volunteers/1
```

## Banco de Dados (DynamoDB)

Tabela esperada: `SolidaryTechVolunteers` (configurável via `AWS_DYNAMODB_TABLE`).

Atributos do item:
- `volunteer_id` (String) - chave primária, UUID gerado pelo serviço
- `name` (String)
- `email` (String)
- `ngo_id` (Number)
- `registered_at` (String) - timestamp Unix

A consulta de voluntários por ONG utiliza uma operação `Scan` com filtro por `ngo_id`. Conforme anotado no código, em cenários complexos de produção índices globais secundários (GSI) seriam exigidos.

Em ambiente local, a tabela é criada automaticamente pelo job `dynamodb-init` do `docker-compose.yml` (executa `dynamodb/create-dynamodb-table.py`).

## Variáveis de Ambiente

Crie um arquivo `.env` na raiz do serviço (exemplo em `.env`):

```env
PORT=8083

AWS_REGION="us-east-1"
AWS_DYNAMODB_TABLE="SolidaryTechVolunteers"
AWS_ENDPOINT_URL_DYNAMODB="http://dynamodb:8000"   # definido no docker-compose
AWS_ACCESS_KEY_ID="local"
AWS_SECRET_ACCESS_KEY="local"
```

| Variável | Obrigatório | Padrão | Descrição |
|----------|-------------|--------|-----------|
| `PORT` | Não | `8083` | Porta que o serviço escuta |
| `AWS_DYNAMODB_TABLE` | Sim | - | Nome da tabela DynamoDB |
| `AWS_REGION` | Não | `us-east-1` | Região AWS |
| `AWS_ENDPOINT_URL_DYNAMODB` | Não | - | Endpoint customizado (ex: DynamoDB Local) |
| `AWS_ACCESS_KEY_ID` | Não | `local` | Credencial AWS (local em dev) |
| `AWS_SECRET_ACCESS_KEY` | Não | `local` | Credencial AWS (local em dev) |

## Como Executar (isolado)

```bash
cd code/fiap-phase5/ms/volunteer-service

# Instalar dependências
pip install -r requirements.txt

# Configurar variáveis de ambiente
export $(cat .env | xargs)

# Rodar com Flask (desenvolvimento)
python app.py

# Ou rodar com Gunicorn (produção/local semelhante ao Docker)
gunicorn --bind 0.0.0.0:8083 app:app
```

> O serviço requer uma tabela DynamoDB acessível. Em ambiente local, aponte `AWS_ENDPOINT_URL_DYNAMODB` para um DynamoDB Local rodando na porta 8000.

## Como Executar (Docker Compose)

O serviço é orquestrado junto com os demais microsserviços pelo `docker-compose.yml` em `code/fiap-phase5/docker/`.

```bash
cd code/fiap-phase5/docker
docker compose up -d volunteer-service dynamodb dynamodb-init
```

O container expõe a porta `8083` e depende do `dynamodb-init` ter completado com sucesso (tabela criada) e do `dynamodb` ter started.

## Testes

O serviço inclui testes em `tests/`. Execute com pytest:

```bash
pip install -r requirements-dev.txt
pytest
```

## Swagger / Documentação da API

Não há um arquivo OpenAPI/Swagger formal neste repositório. Os endpoints estão documentados acima na seção "Endpoints".

## Estrutura de Pastas

```
volunteer-service/
├── app.py              # Aplicação Flask
├── Dockerfile          # Imagem multi-stage (build + runtime)
├── .env                # Variáveis de ambiente (local)
├── requirements.txt    # Dependências Python
├── requirements-dev.txt# Dependências de desenvolvimento
├── pytest.ini          # Configuração do pytest
└── tests/              # Testes automatizados
```

## Observações

- O healthcheck do Docker usa `curl -f http://localhost:8083/health` (definido no `docker-compose.yml`).
- O Dockerfile executa o container como usuário não-root (`volunteer-service`, uid 8888).
- A conexão com o DynamoDB é estabelecida na inicialização do app; se falhar, o serviço encerra com `sys.exit(1)`.
- O campo `ngo_id` é convertido para `int` antes de gravar no DynamoDB.
- Nenhuma autenticação/autorização está implementada nos endpoints.