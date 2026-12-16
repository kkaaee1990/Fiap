import importlib
from unittest.mock import MagicMock

import boto3
import pytest

PAYLOAD = {"name": "Ana", "email": "ana@exemplo.org", "ngo_id": "1"}


@pytest.fixture
def ctx(monkeypatch):
    """Importa a aplicação com o DynamoDB substituído por um mock."""
    resource = MagicMock()
    monkeypatch.setenv("AWS_DYNAMODB_TABLE", "tabela-teste")
    monkeypatch.setattr(boto3, "resource", lambda *a, **k: resource)
    module = importlib.reload(importlib.import_module("app"))
    # Evita depender do submódulo real boto3.dynamodb.conditions no scan
    monkeypatch.setattr(module, "boto3", MagicMock())
    return module.app.test_client(), resource.Table.return_value


def test_health(ctx):
    client, _ = ctx
    response = client.get("/health")
    assert response.status_code == 200
    assert response.get_json() == {"status": "ok", "service": "volunteer-service"}


def test_register_volunteer(ctx):
    client, table = ctx
    response = client.post("/volunteers", json=PAYLOAD)
    assert response.status_code == 201
    assert response.get_json()["ngo_id"] == 1
    table.put_item.assert_called_once()


def test_register_volunteer_missing_fields(ctx):
    client, table = ctx
    assert client.post("/volunteers", json={"name": "Ana"}).status_code == 400
    table.put_item.assert_not_called()


def test_register_volunteer_dynamodb_error(ctx):
    client, table = ctx
    table.put_item.side_effect = RuntimeError("falha")
    assert client.post("/volunteers", json=PAYLOAD).status_code == 500


def test_list_volunteers(ctx):
    client, table = ctx
    table.scan.return_value = {"Items": [{"volunteer_id": "x"}]}
    response = client.get("/volunteers/1")
    assert response.status_code == 200
    assert response.get_json() == [{"volunteer_id": "x"}]


def test_list_volunteers_dynamodb_error(ctx):
    client, table = ctx
    table.scan.side_effect = RuntimeError("falha")
    assert client.get("/volunteers/1").status_code == 500


def test_metrics_endpoint(ctx):
    """As métricas saem com os nomes usados nos dashboards; /health não entra no SLI."""
    client, _ = ctx
    client.get("/health")
    client.post("/volunteers", json={"name": "Ana"})
    body = client.get("/metrics").get_data(as_text=True)
    assert 'flask_http_request_total{method="POST",status="400"} 1.0' in body
    assert "flask_http_request_duration_seconds_bucket" in body
    assert 'endpoint="register_volunteer"' in body
    assert 'endpoint="health"' not in body
