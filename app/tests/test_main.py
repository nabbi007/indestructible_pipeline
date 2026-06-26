"""Minimal tests. The pipeline runs these before it ever builds the image —
a red test stops the artifact from being created at all."""

from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_root_reports_build_version():
    resp = client.get("/")
    assert resp.status_code == 200
    assert "build_version" in resp.json()


def test_healthz_is_alive():
    resp = client.get("/healthz")
    assert resp.status_code == 200
    assert resp.json()["status"] == "alive"


def test_readyz_reports_db_unreachable_without_db():
    # With no database configured, readiness must fail closed (503), not crash.
    resp = client.get("/readyz")
    assert resp.status_code == 503
    assert resp.json()["status"] == "not-ready"


def test_api_status_shape():
    # The dashboard relies on this shape: service always alive, database carries
    # live reachability (false here, since no DB is configured in tests).
    resp = client.get("/api/status")
    assert resp.status_code == 200
    body = resp.json()
    assert body["service"]["status"] == "alive"
    assert "build_version" in body["service"]
    assert body["database"]["reachable"] is False
