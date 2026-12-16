import importlib
from unittest.mock import MagicMock

import psycopg2
import psycopg2.pool
import pytest

PAYLOAD = {"name": "ONG", "email": "a@b.org", "cause": "Fome", "city": "Osasco"}


@pytest.fixture
def ctx(monkeypatch):
    """Importa a aplicação com o pool do PostgreSQL substituído por um mock."""
    pool = MagicMock()
    monkeypatch.setenv("DATABASE_URL", "postgres://test@localhost/test")
    monkeypatch.setattr(psycopg2.pool, "SimpleConnectionPool", lambda *a, **k: pool)
    module = importlib.reload(importlib.import_module("app"))
    conn = pool.getconn.return_value
    cursor = conn.cursor.return_value.__enter__.return_value
    return module.app.test_client(), pool, conn, cursor


def test_health(ctx):
    client, *_ = ctx
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok", "service": "ngo-service"}


def test_create_ngo(ctx):
    client, pool, conn, cursor = ctx
    cursor.fetchone.return_value = {"id": 1, **PAYLOAD}
    response = client.post("/ngos", json=PAYLOAD)
    assert response.status_code == 201
    assert response.get_json()["id"] == 1
    conn.commit.assert_called_once()
    pool.putconn.assert_called_once_with(conn)


def test_create_ngo_missing_fields(ctx):
    client, pool, *_ = ctx
    response = client.post("/ngos", json={"name": "ONG"})
    assert response.status_code == 400
    pool.getconn.assert_not_called()


@pytest.mark.parametrize(
    "error, status",
    [(psycopg2.IntegrityError(), 409), (RuntimeError("falha"), 500)],
)
def test_create_ngo_database_errors(ctx, error, status):
    client, pool, conn, cursor = ctx
    cursor.execute.side_effect = error
    response = client.post("/ngos", json=PAYLOAD)
    assert response.status_code == status
    conn.rollback.assert_called_once()
    pool.putconn.assert_called_once_with(conn)


def test_list_ngos(ctx):
    client, _, _, cursor = ctx
    cursor.fetchall.return_value = [{"id": 1}]
    response = client.get("/ngos")
    assert response.status_code == 200
    assert response.get_json() == [{"id": 1}]


def test_list_ngos_database_error(ctx):
    client, _, _, cursor = ctx
    cursor.execute.side_effect = RuntimeError("falha")
    assert client.get("/ngos").status_code == 500


def test_metrics_endpoint(ctx):
    """As métricas saem com os nomes usados nos dashboards; /health não entra no SLI."""
    client, *_ = ctx
    client.get("/health")
    client.post("/ngos", json={"name": "ONG"})
    body = client.get("/metrics").get_data(as_text=True)
    assert 'flask_http_request_total{method="POST",status="400"} 1.0' in body
    assert "flask_http_request_duration_seconds_bucket" in body
    assert 'endpoint="create_ngo"' in body
    assert 'endpoint="health"' not in body
