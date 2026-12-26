import uuid
from collections.abc import Iterator
from typing import Any

import pytest
from fastapi.testclient import TestClient

from tests.helpers import signup, truncate


@pytest.fixture(autouse=True)
def clean(migrated: None) -> Iterator[None]:
    truncate()
    yield


def body(**over: Any) -> dict[str, Any]:
    base: dict[str, Any] = {
        "started_at": "2026-12-26T10:00:00+05:30",
        "ended_at": "2026-12-26T10:25:00+05:30",
        "target_min": 25,
        "focus_sec": 1500,
        "breaks_taken": 1,
        "cues_shown": 2,
        "cues_accepted": 1,
        "valid_readings": 120,
        "pulse_mean": 72.0,
        "pulse_min": 64.0,
        "pulse_max": 88.0,
        "breath_mean": 14.0,
        "breath_min": 11.0,
        "breath_max": 18.0,
        "hrv_rmssd_mean": 42.0,
        "used_demo_mode": False,
    }
    base.update(over)
    return base


def test_put_create_then_update_then_get(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    sid = uuid.uuid4()
    r = client.put(f"/api/v1/sessions/{sid}", json=body(), headers=h)
    assert r.status_code == 201
    assert r.json()["pulse_mean"] == 72.0
    r = client.put(f"/api/v1/sessions/{sid}", json=body(focus_sec=1400), headers=h)
    assert r.status_code == 200
    assert client.get(f"/api/v1/sessions/{sid}", headers=h).json()["focus_sec"] == 1400


def test_sync_off_returns_409(client: TestClient) -> None:
    h = signup(client, "off@example.com", sync=False)
    r = client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(), headers=h)
    assert r.status_code == 409
    assert r.json()["error"]["code"] == "sync_disabled"


def test_other_user_gets_404_everywhere(client: TestClient) -> None:
    a = signup(client, "a@example.com")
    b = signup(client, "b@example.com")
    sid = uuid.uuid4()
    assert client.put(f"/api/v1/sessions/{sid}", json=body(), headers=a).status_code == 201
    assert client.get(f"/api/v1/sessions/{sid}", headers=b).status_code == 404
    assert client.delete(f"/api/v1/sessions/{sid}", headers=b).status_code == 404
    assert (
        client.put(f"/api/v1/sessions/{sid}", json=body(focus_sec=1), headers=b).status_code == 404
    )
    assert client.get("/api/v1/sessions", headers=b).json()["items"] == []
    assert client.get(f"/api/v1/sessions/{sid}", headers=a).json()["focus_sec"] == 1500


def test_list_newest_first_with_limit_and_before(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    for day in (24, 25, 26):
        start = f"2026-12-{day}T10:00:00+00:00"
        end = f"2026-12-{day}T10:25:00+00:00"
        r = client.put(
            f"/api/v1/sessions/{uuid.uuid4()}",
            json=body(started_at=start, ended_at=end),
            headers=h,
        )
        assert r.status_code == 201
    items = client.get("/api/v1/sessions?limit=2", headers=h).json()["items"]
    assert [i["started_at"][:10] for i in items] == ["2026-12-26", "2026-12-25"]
    older = client.get(
        "/api/v1/sessions", params={"before": "2026-12-25T00:00:00Z"}, headers=h
    ).json()["items"]
    assert [i["started_at"][:10] for i in older] == ["2026-12-24"]


def test_delete_works_even_with_sync_off(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    sid = uuid.uuid4()
    client.put(f"/api/v1/sessions/{sid}", json=body(), headers=h)
    client.patch("/api/v1/me", json={"cloud_sync_enabled": False}, headers=h)
    assert client.delete(f"/api/v1/sessions/{sid}", headers=h).status_code == 204
    assert client.get(f"/api/v1/sessions/{sid}", headers=h).status_code == 404


@pytest.mark.parametrize(
    "over",
    [
        {"pulse_mean": 500.0},
        {"breath_max": 2.0},
        {"ended_at": "2026-12-26T09:00:00+05:30"},
        {"cues_accepted": 5},
        {"pulse_min": None},
        {"pulse_min": 80.0},
        {"started_at": "2026-12-26T10:00:00"},
        {"raw_frames": "abc"},
        {"target_min": 0},
    ],
)
def test_rejects_bad_aggregates(client: TestClient, over: dict[str, Any]) -> None:
    h = signup(client, "a@example.com")
    r = client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(**over), headers=h)
    assert r.status_code == 422


def test_session_without_vitals_is_fine(client: TestClient) -> None:
    h = signup(client, "a@example.com")
    nulls = {
        k: None
        for k in (
            "pulse_mean",
            "pulse_min",
            "pulse_max",
            "breath_mean",
            "breath_min",
            "breath_max",
            "hrv_rmssd_mean",
        )
    }
    r = client.put(f"/api/v1/sessions/{uuid.uuid4()}", json=body(**nulls), headers=h)
    assert r.status_code == 201


def test_sessions_need_auth(client: TestClient) -> None:
    assert client.get("/api/v1/sessions").status_code == 401
