import json
import logging

from fastapi.testclient import TestClient

from app.logging import JsonFormatter, request_id_var
from app.middleware import SECURITY_HEADERS


def test_security_headers_and_generated_request_id(client: TestClient) -> None:
    r = client.get("/healthz")
    for key in SECURITY_HEADERS:
        assert key in r.headers
    assert len(r.headers["x-request-id"]) == 32


def test_valid_request_id_is_echoed(client: TestClient) -> None:
    r = client.get("/healthz", headers={"X-Request-ID": "abc12345-judge"})
    assert r.headers["x-request-id"] == "abc12345-judge"


def test_bad_request_id_is_replaced(client: TestClient) -> None:
    r = client.get("/healthz", headers={"X-Request-ID": "<script>"})
    assert r.headers["x-request-id"] != "<script>"


def test_404_uses_error_envelope(client: TestClient) -> None:
    r = client.get("/nope")
    assert r.status_code == 404
    body = r.json()["error"]
    assert body["code"] == "not_found"
    assert body["request_id"] == r.headers["x-request-id"]


def test_unhandled_error_hides_details(client: TestClient) -> None:
    app = client.app

    @app.get("/boom")  # type: ignore[attr-defined]
    def boom() -> None:
        raise RuntimeError("secret detail")

    r = client.get("/boom")
    assert r.status_code == 500
    assert "secret detail" not in r.text
    assert r.json()["error"]["code"] == "internal_error"


def test_validation_error_envelope(client: TestClient) -> None:
    app = client.app

    @app.get("/needs-int")  # type: ignore[attr-defined]
    def needs_int(n: int) -> dict[str, int]:
        return {"n": n}

    r = client.get("/needs-int?n=abc")
    assert r.status_code == 422
    assert r.json()["error"]["code"] == "invalid_request"


def test_json_formatter_keeps_only_safe_extras() -> None:
    token = request_id_var.set("rid-1")
    try:
        rec = logging.LogRecord("t", logging.INFO, __file__, 1, "hello", None, None)
        rec.path = "/healthz"
        rec.password = "hunter2"
        out = json.loads(JsonFormatter().format(rec))
    finally:
        request_id_var.reset(token)
    assert out["msg"] == "hello"
    assert out["request_id"] == "rid-1"
    assert out["path"] == "/healthz"
    assert "password" not in out
