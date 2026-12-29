# NGO Service - SolidaryTech

Microsserviço responsável pelo cadastro e consulta de Organizações Não Governamentais (ONGs) da plataforma SolidaryTech.

## Visão Geral

O `ngo-service` expõe uma API REST para criar ONGs e listar todas as ONGs cadastradas. Os dados são persistidos em um banco PostgreSQL dedicado.

## Tecnologias

| Item | Versão / Detalhe |
|------|------------------|
| Linguagem | Python 3.13 |
| Framework | Flask 3.1.3 |
| Servidor WSGI | Gunicorn 27.0.1 |
| Banco de dados | PostgreSQL 17 (psycopg2-binary 2.9.13) |
| Variáveis de ambiente | `python-dotenv` 1.2.4 |
| Porta | 8081 |

## Endpoints

| Método | Caminho | Descrição | Body de requisição | Resposta de sucesso |
|--------|---------|-----------|--------------------|---------------------|
| `GET` | `/health` | Health check do serviço | - | `{"status": "ok", "service": "ngo-service"}` |
| `POST` | `/ngos` | Cadastra uma nova ONG | `{"name", "email", "cause", "city"}` | `201` com o objeto da ONG criada |
| `GET` | `/ngos` | Lista todas as ONGs cadastradas | - | `200` com lista de ONGs |

### Exemplo - Cadastrar ONG

```bash
curl -X POST http://localhost:8081/ngos \
  -H "Content-Type: application/json" \
  -d '{"name":"Anjos de Patas","email":"contato@anjosdepatas.org","cause":"Proteção Animal","city":"Osasco"}'
```

### Exemplo - Listar ONGs

```bash
curl http://localhost:8081/ngos
```

## Banco de Dados

Tabela criada automaticamente pelo script `db/init.sql`:

```sql
CREATE TABLE IF NOT EXISTS ngos (
    id SERIAL PRIMARY KEY,
    name VARCHAR(150) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    cause VARCHAR(100) NOT NULL,
    city VARCHAR(100) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);
```

O script também insere duas ONGs de exemplo: `Anjos de Patas` e `Educa Mais`.

## Variáveis de Ambiente

Crie um arquivo `.env` na raiz do serviço (exemplo em `.env`):

```env
PORT=8081
DATABASE_URL="postgres://SEU_USUARIO:SUA_SENHA@localhost:5432/ngo_db"
```

| Variável | Obrigatório | Padrão | Descrição |
|----------|-------------|--------|-----------|
| `PORT` | Não | `8081` | Porta que o serviço escuta |
| `DATABASE_URL` | Sim | - | String de conexão PostgreSQL |

## Como Executar (isolado)

```bash
cd code/fiap-phase5/ms/ngo-service

# Instalar dependências
pip install -r requirements.txt

# Configurar variáveis de ambiente
cp .env.example .env   # ou edite o .env existente
export $(cat .env | xargs)

# Rodar com Flask (desenvolvimento)
python app.py

# Ou rodar com Gunicorn (produção/local semelhante ao Docker)
gunicorn --bind 0.0.0.0:8081 app:app
```

## Como Executar (Docker Compose)

O serviço é orquestrado junto com os demais microsserviços pelo `docker-compose.yml` em `code/fiap-phase5/docker/`.

```bash
cd code/fiap-phase5/docker
docker compose up -d ngo-service ngo-service-db
```

O container expõe a porta `8081` e depende do `ngo-service-db` estar `healthy`.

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
ngo-service/
├── app.py              # Aplicação Flask
├── Dockerfile          # Imagem multi-stage (build + runtime)
├── .env                # Variáveis de ambiente (local)
├── requirements.txt    # Dependências Python
├── requirements-dev.txt# Dependências de desenvolvimento
├── pytest.ini          # Configuração do pytest
├── db/
│   └── init.sql        # Script de inicialização do banco (schema + seed)
└── tests/              # Testes automatizados
```

## Observações

- O healthcheck do Docker usa `curl -f http://localhost:8081/health` (definido no `docker-compose.yml`).
- O Dockerfile executa o container como usuário não-root (`ngo-service`, uid 8888).
- A conexão com o banco usa um pool simples (`SimpleConnectionPool`) com 1 a 10 conexões.
- Email é campo único: tentar cadastrar um email já existente retorna `409 Conflict`.