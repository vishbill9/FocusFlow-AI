"""GET /healthz for the uptime check (H-REL-2)."""

from typing import Literal

from fastapi import APIRouter, Response
from pydantic import BaseModel

from app import db
from app.config import get_settings

router = APIRouter()


class Health(BaseModel):
    """Health response."""

    status: Literal["ok", "degraded"]
    db: Literal["ok", "down"]
    version: str


@router.get("/healthz", response_model=Health)
def healthz(response: Response) -> Health:
    """Report app and database health; 503 when the database is down."""
    db_ok = db.ping()
    if not db_ok:
        response.status_code = 503
    return Health(
        status="ok" if db_ok else "degraded",
        db="ok" if db_ok else "down",
        version=get_settings().release,
    )
