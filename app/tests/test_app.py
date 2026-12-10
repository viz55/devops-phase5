import socket

import app as app_module
import pytest


@pytest.fixture
def client():
    app_module.app.config["TESTING"] = True
    return app_module.app.test_client()


class FakeCursor:
    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        return False

    def execute(self, sql, params=None):
        self.sql = sql

    def fetchone(self):
        return (7,)


class FakeConnection:
    def cursor(self):
        return FakeCursor()

    def close(self):
        pass


@pytest.fixture
def with_database(monkeypatch):
    monkeypatch.setattr(app_module, "get_connection", lambda: FakeConnection())


def test_health_returns_200(client):
    assert client.get("/health").status_code == 200


def test_health_body_is_status_ok(client):
    assert client.get("/health").get_json() == {"status": "ok"}


def test_health_is_json(client):
    assert client.get("/health").mimetype == "application/json"


def test_unknown_route_returns_404(client):
    assert client.get("/does-not-exist").status_code == 404


def test_post_to_health_is_not_allowed(client):
    assert client.post("/health").status_code == 405


def test_index_without_database_returns_503(client, monkeypatch):
    for name in ("MARIADB_DATABASE", "MARIADB_USER", "MARIADB_PASSWORD"):
        monkeypatch.delenv(name, raising=False)
    response = client.get("/")
    assert response.status_code == 503
    assert response.get_json()["database"] == "unavailable"


def test_index_with_database_returns_visit_count(client, with_database):
    response = client.get("/")
    assert response.status_code == 200
    body = response.get_json()
    assert body["database"] == "connected"
    assert body["total_visits"] == 7


def test_index_reports_the_serving_host(client, with_database):
    assert client.get("/").get_json()["served_by"] == socket.gethostname()


def test_index_reports_the_environment(client, with_database, monkeypatch):
    monkeypatch.setenv("APP_ENV", "testing")
    assert client.get("/").get_json()["environment"] == "testing"


def test_version_defaults_to_unknown(client, monkeypatch):
    monkeypatch.delenv("APP_VERSION", raising=False)
    assert client.get("/version").get_json() == {"version": "unknown"}


def test_version_reports_the_build_commit(client, monkeypatch):
    monkeypatch.setenv("APP_VERSION", "abc1234")
    assert client.get("/version").get_json() == {"version": "abc1234"}
