"""
HydraX DevOps Engineer take-home v1 — Python tests.

These tests run against the FastAPI app in-process. They use TestClient with a
patched DB pool so they don't need a real Postgres.
"""
from __future__ import annotations

from unittest.mock import MagicMock

import pytest
from fastapi.testclient import TestClient

from app import app


@pytest.fixture
def client(monkeypatch):
    """TestClient that mocks the DB pool so tests don't need Postgres."""
    mock_pool = MagicMock()
    mock_conn = MagicMock()
    mock_conn.__enter__ = lambda self: self
    mock_conn.__exit__ = lambda *args: None
    mock_pool.connection.return_value = mock_conn
    app.state.pool = mock_pool
    with TestClient(app) as c:
        yield c, mock_conn


def test_healthz_returns_ok(client):
    c, _ = client
    resp = c.get("/healthz")
    assert resp.status_code == 200
    body = resp.json()
    assert body["status"] == "ok"
    assert "build_sha" in body


def test_healthz_does_not_touch_db(client):
    c, mock_conn = client
    c.get("/healthz")
    mock_conn.execute.assert_not_called()


def test_readyz_returns_503_when_db_unreachable(client):
    import psycopg
    c, mock_conn = client
    mock_conn.execute.side_effect = psycopg.OperationalError("connection refused")
    resp = c.get("/readyz")
    assert resp.status_code == 503
    assert resp.json()["status"] == "not_ready"


def test_request_id_is_echoed(client):
    c, _ = client
    resp = c.get("/healthz", headers={"x-request-id": "test-req-123"})
    assert resp.headers["x-request-id"] == "test-req-123"


def test_request_id_is_generated_when_missing(client):
    c, _ = client
    resp = c.get("/healthz")
    assert "x-request-id" in resp.headers
    assert len(resp.headers["x-request-id"]) > 0


def test_create_message_rejects_empty_body(client):
    c, _ = client
    resp = c.post("/v1/messages", json={"body": ""})
    assert resp.status_code == 422


def test_create_message_rejects_oversize_body(client):
    c, _ = client
    resp = c.post("/v1/messages", json={"body": "x" * 1001})
    assert resp.status_code == 422
