"""Seed accounts. Run: python -m app.seed judge [--new-password]
                     python -m app.seed admin EMAIL [--new-password]

The account is marked is_synthetic: it holds made-up data only, can't be deleted
through the API, and gets a larger daily AI allowance so several judges can share it.
"""

import secrets
import sys
import uuid
from datetime import UTC, datetime, timedelta

from sqlalchemy import text

from app.db import get_engine
from app.schemas import SessionAggregate
from app.security import hash_password
from app.services import sessions

JUDGE_EMAIL = "judge@example.com"
JUDGE_NAME = "Demo Judge"
CONSENT_VERSION = "1.0.0"
# (days ago, target min, focus min, breaks, pulse mean, breath mean, hrv) - all made up.
SAMPLE = [
    (1, 25, 25, 1, 68.4, 13.2, 48.0),
    (2, 45, 41, 2, 72.1, 14.6, 41.5),
    (3, 15, 15, 0, 70.3, 13.8, 52.2),
    (4, 25, 22, 1, 75.8, 15.9, 37.9),
    (5, 25, 25, 1, 66.9, 12.7, 55.4),
    (6, 5, 5, 0, 71.5, 14.1, 46.3),
    (7, 45, 45, 2, 69.2, 13.5, 50.8),
]


def sample_sessions(now: datetime) -> list[tuple[uuid.UUID, SessionAggregate]]:
    """Seven made-up sessions, one a day; ids are stable so a re-run replaces them."""
    out = []
    for days, target, focus, breaks, pulse, breath, hrv in SAMPLE:
        start = (now - timedelta(days=days)).replace(hour=10, minute=0, second=0, microsecond=0)
        agg = SessionAggregate(
            started_at=start,
            ended_at=start + timedelta(minutes=focus + breaks * 5),
            target_min=target,
            focus_sec=focus * 60,
            breaks_taken=breaks,
            cues_shown=breaks + 1,
            cues_accepted=breaks,
            valid_readings=focus * 12,
            pulse_mean=pulse,
            pulse_min=round(pulse - 6.5, 1),
            pulse_max=round(pulse + 8.0, 1),
            breath_mean=breath,
            breath_min=round(breath - 2.0, 1),
            breath_max=round(breath + 2.5, 1),
            hrv_rmssd_mean=hrv,
            used_demo_mode=True,
        )
        out.append((uuid.uuid5(uuid.NAMESPACE_URL, f"focusflow-judge-{days}"), agg))
    return out


def ensure_judge(new_password: bool) -> tuple[uuid.UUID, str | None]:
    """Create the judge account (or reset its password); returns its id and any new password."""
    password = secrets.token_urlsafe(12) if new_password else None
    with get_engine().begin() as conn:
        uid = conn.execute(
            text("SELECT id FROM ff.users WHERE email = :e"), {"e": JUDGE_EMAIL}
        ).scalar_one_or_none()
        if uid is None:
            password = password or secrets.token_urlsafe(12)
            uid = uuid.uuid4()
            conn.execute(
                text(
                    "INSERT INTO ff.users (id, email, password_hash, display_name, is_synthetic, "
                    "cloud_sync_enabled) VALUES (:id, :e, :p, :n, true, true)"
                ),
                {"id": uid, "e": JUDGE_EMAIL, "p": hash_password(password), "n": JUDGE_NAME},
            )
        elif password:
            conn.execute(
                text("UPDATE ff.users SET password_hash = :p WHERE id = :id"),
                {"id": uid, "p": hash_password(password)},
            )
        conn.execute(
            text(
                "UPDATE ff.users SET is_synthetic = true, cloud_sync_enabled = true, "
                "deleted_at = NULL WHERE id = :id"
            ),
            {"id": uid},
        )
        for kind, granted in (
            ("camera_processing", True),
            ("cloud_sync", True),
            ("ai_coach", True),
            ("sdk_telemetry", False),
        ):
            conn.execute(
                text(
                    "INSERT INTO ff.consents (id, user_id, kind, version, granted) "
                    "VALUES (:id, :u, :k, :v, :g)"
                ),
                {"id": uuid.uuid4(), "u": uid, "k": kind, "v": CONSENT_VERSION, "g": granted},
            )
    return uid, password


def seed_judge(new_password: bool = False) -> tuple[uuid.UUID, str | None]:
    """Judge account plus fresh sample sessions."""
    uid, password = ensure_judge(new_password)
    for sid, agg in sample_sessions(datetime.now(UTC)):
        sessions.upsert(uid, sid, agg)
    return uid, password


def ensure_admin(email: str, new_password: bool) -> str | None:
    """Create an admin account, or give an existing account the admin role."""
    password = secrets.token_urlsafe(16) if new_password else None
    with get_engine().begin() as conn:
        uid = conn.execute(
            text("SELECT id FROM ff.users WHERE email = :e"), {"e": email}
        ).scalar_one_or_none()
        if uid is None:
            password = password or secrets.token_urlsafe(16)
            conn.execute(
                text(
                    "INSERT INTO ff.users (id, email, password_hash, display_name, role) "
                    "VALUES (:id, :e, :p, 'Admin', 'admin')"
                ),
                {"id": uuid.uuid4(), "e": email, "p": hash_password(password)},
            )
            return password
        conn.execute(text("UPDATE ff.users SET role = 'admin' WHERE id = :id"), {"id": uid})
        if password:
            conn.execute(
                text("UPDATE ff.users SET password_hash = :p WHERE id = :id"),
                {"id": uid, "p": hash_password(password)},
            )
    return password


USAGE = "usage: python -m app.seed judge [--new-password] | admin EMAIL [--new-password]"


def main(argv: list[str]) -> int:
    """Entry point."""
    args = argv[1:]
    new_password = "--new-password" in args
    rest = [a for a in args if a != "--new-password"]
    if rest == ["judge"]:
        _, password = seed_judge(new_password)
        print(f"Judge account: {JUDGE_EMAIL} (7 sample sessions, all marked as demo data)")
        hint = "Keep it for the DEV post's test credentials. It is not shown again."
    elif len(rest) == 2 and rest[0] == "admin" and "@" in rest[1]:  # noqa: PLR2004
        password = ensure_admin(rest[1].strip().lower(), new_password)
        print(f"Admin account: {rest[1].strip().lower()}")
        hint = "Use it to sign in to the admin dashboard. Keep it private."
    else:
        print(USAGE, file=sys.stderr)
        return 2
    if password:
        print(f"Password: {password}")
        print(hint)
    else:
        print("Password unchanged. Add --new-password to set a new one.")
    return 0


if __name__ == "__main__":  # pragma: no cover
    raise SystemExit(main(sys.argv))
