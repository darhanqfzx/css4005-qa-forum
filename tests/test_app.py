import pytest
from fastapi.testclient import TestClient

from app.config import ConfigError, load_settings
from app.main import create_app
from app.security import check_password

GOOD_KEY = "x" * 40


@pytest.fixture
def client(tmp_path, monkeypatch):
    monkeypatch.setenv("SECRET_KEY", GOOD_KEY)
    monkeypatch.setenv("DB_URL", "sqlite://")
    monkeypatch.setenv("STORAGE_BACKEND", "local")
    monkeypatch.setenv("BUCKET", str(tmp_path / "uploads"))
    monkeypatch.setenv("APP_OWNER", "Test Student 123")
    with TestClient(create_app()) as c:
        yield c


def test_health_and_ready(client):
    assert client.get("/healthz").json() == {"status": "ok"}
    r = client.get("/readyz")
    assert r.status_code == 200
    assert r.json()["checks"] == {"db": True, "storage": True}


def test_home_and_info_show_owner(client):
    assert "Test Student 123" in client.get("/").text
    info = client.get("/info").json()
    assert info["owner"] == "Test Student 123"
    assert info["db_engine"] == "sqlite"


def test_items_crud(client):
    r = client.post("/api/items", json={"title": "Lab 1", "description": "docker"})
    assert r.status_code == 201
    item_id = r.json()["id"]
    assert client.get(f"/api/items/{item_id}").json()["title"] == "Lab 1"
    r = client.put(f"/api/items/{item_id}", json={"title": "Lab 1 v2"})
    assert r.json()["title"] == "Lab 1 v2"
    assert len(client.get("/api/items").json()) == 1
    assert client.delete(f"/api/items/{item_id}").status_code == 204
    assert client.get(f"/api/items/{item_id}").status_code == 404


def test_attachment_roundtrip(client):
    item_id = client.post("/api/items", json={"title": "with file"}).json()["id"]
    r = client.post(f"/api/items/{item_id}/attachment", files={"file": ("a.txt", b"hello", "text/plain")})
    assert r.json()["attachment_name"] == "a.txt"
    assert client.get(f"/api/items/{item_id}/attachment").content == b"hello"


def test_metrics(client):
    client.post("/api/items", json={"title": "m"})
    body = client.get("/metrics").text
    assert "http_requests_total" in body
    assert "items_total 1.0" in body
    assert "db_up 1.0" in body


def test_password_checker(client):
    weak = client.post("/api/admin/check-password", json={"password": "password"}).json()
    assert weak["ok"] is False
    assert weak["rules"]["not_common"] is False
    assert check_password("Str0ng!Passw0rd#2026")["ok"] is True
    assert check_password("Short1!", min_length=12)["rules"]["min_length"] is False


def test_secret_key_required(monkeypatch):
    monkeypatch.setenv("DB_URL", "sqlite://")
    monkeypatch.setenv("SECRET_KEY", "too-short")
    with pytest.raises(ConfigError):
        load_settings()


def test_secrets_from_files(tmp_path, monkeypatch):
    (tmp_path / "key").write_text(GOOD_KEY + "\n")
    (tmp_path / "pw").write_text("p@ss/word")
    monkeypatch.delenv("SECRET_KEY", raising=False)
    monkeypatch.setenv("SECRET_KEY_FILE", str(tmp_path / "key"))
    monkeypatch.setenv("DB_PASSWORD_FILE", str(tmp_path / "pw"))
    monkeypatch.setenv("DB_URL", "postgresql+psycopg://app_rw:${DB_PASSWORD}@db:5432/campus")
    s = load_settings()
    assert s.secret_key == GOOD_KEY
    assert s.db_url == "postgresql+psycopg://app_rw:p%40ss%2Fword@db:5432/campus"
    assert s.db_engine == "postgresql"


def test_password_policy_16_no_symbol():
    """Variant policy: min length 16, symbol NOT required."""
    assert check_password("Correct7HorseBattery", min_length=16, require_symbol=False)["ok"] is True
    short = check_password("Correct7Horse12", min_length=16, require_symbol=False)  # 15 chars
    assert short["ok"] is False and short["rules"]["min_length"] is False
    assert "has_symbol" not in check_password("Correct7HorseBattery", min_length=16, require_symbol=False)["rules"]
    assert check_password("Correct7HorseBattery", min_length=16, require_symbol=True)["ok"] is False


def test_password_endpoint_uses_variant_policy(client):
    ok = client.post("/api/admin/check-password", json={"password": "Correct7HorseBattery"}).json()
    assert ok["ok"] is True and ok["min_length"] == 16 and ok["require_symbol"] is False
    bad = client.post("/api/admin/check-password", json={"password": "Correct7Horse12"}).json()
    assert bad["ok"] is False


def test_generated_passwords_meet_policy():
    """CI gate: any password we generate for DB users must satisfy the policy."""
    import secrets

    alphabet = "abcdefghijkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"
    for _ in range(50):
        pw = "".join(secrets.choice(alphabet) for _ in range(24)) + "aA1"
        assert check_password(pw, min_length=16, require_symbol=False)["ok"] is True


def test_s3_presigned_url_is_short_lived(monkeypatch):
    monkeypatch.setenv("AWS_ACCESS_KEY_ID", "test")
    monkeypatch.setenv("AWS_SECRET_ACCESS_KEY", "test")
    monkeypatch.setenv("AWS_DEFAULT_REGION", "us-east-1")
    from app.storage import S3Storage

    url = S3Storage("ci-darkhan-kunanbai-5372-files").presigned_url("1/a.txt", "a.txt", 300)
    assert "X-Amz-Expires=300" in url and "ci-darkhan-kunanbai-5372-files" in url


def test_default_download_for_local_storage(client):
    item = client.post("/api/items", json={"title": "How do I roll back?"}).json()
    client.post(f"/api/items/{item['id']}/attachment", files={"file": ("a.txt", b"hello", "text/plain")})
    r = client.get(f"/api/items/{item['id']}/attachment", follow_redirects=False)
    assert r.status_code == 200 and r.content == b"hello"
