"""Admin dashboard API. Only accounts with role 'admin'; everyone else gets 404."""

from typing import Annotated, Any

from fastapi import APIRouter, Depends, HTTPException, Query

from app import ratelimit
from app.deps import current_user
from app.schemas import AdminConfigPatch
from app.services import admin
from app.services.auth import User


def admin_user(user: Annotated[User, Depends(current_user)]) -> User:
    """The signed-in admin; other accounts can't tell these routes exist."""
    if user.role != "admin":
        raise HTTPException(404, "not_found")
    return user


AdminUser = Annotated[User, Depends(admin_user)]
router = APIRouter(prefix="/api/v1/admin", tags=["admin"])


@router.get("/overview")
def overview(_: AdminUser) -> dict[str, Any]:
    """Users, sessions and AI numbers; demo data counted apart."""
    return admin.overview()


@router.get("/ai-usage")
def ai_usage(_: AdminUser, days: Annotated[int, Query(ge=1, le=90)] = 14) -> dict[str, Any]:
    """AI calls per day and model."""
    return {"days": days, "rows": admin.ai_usage(days)}


@router.get("/config")
def get_config(_: AdminUser) -> dict[str, Any]:
    """Live AI settings, including the kill switch."""
    return admin.get_config()


@router.patch("/config")
def patch_config(user: AdminUser, body: AdminConfigPatch) -> dict[str, Any]:
    """Change AI settings at runtime (no redeploy). 30 changes per hour."""
    ratelimit.hit(f"admin:config:{user.id}", limit=30, window_sec=3600)
    return admin.update_config(user.id, body.model_dump(exclude_unset=True))
