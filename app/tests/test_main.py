from fastapi.testclient import TestClient

from app.main import EMISSION_FACTOR, app

client = TestClient(app)


def test_healthz():
    r = client.get("/healthz")
    assert r.status_code == 200
    assert r.json() == {"status": "ok"}


def test_electricity_emissions():
    r = client.get("/api/v1/emissions/electricity", params={"kwh": 1000})
    assert r.status_code == 200
    body = r.json()
    assert body["kgco2e"] == round(1000 * EMISSION_FACTOR, 4)
    assert body["tco2e"] == round(body["kgco2e"] / 1000, 6)


def test_negative_kwh_rejected():
    r = client.get("/api/v1/emissions/electricity", params={"kwh": -5})
    assert r.status_code == 422


def test_chaos_disabled_by_default():
    assert client.get("/api/v1/chaos").status_code == 404


def test_metrics_exposed():
    client.get("/healthz")
    r = client.get("/metrics")
    assert r.status_code == 200
    assert "http_requests_total" in r.text
    assert 'path="/healthz"' in r.text
