"""Tests for the `/health` endpoint."""

from fastapi.testclient import TestClient

from app.main import app


def test_health_endpoint_returns_ok() -> None:
    """Verify `GET /health` responds with HTTP 200 and expected status payload."""
    client = TestClient(app)
    response = client.get("/health")

    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["service"] == "CALORI API"
    assert payload["version"] == "0.1.0"
