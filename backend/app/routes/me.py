"""/api/v1/me: the signed-in account."""

from fastapi import APIRouter

from app.deps import CurrentUser
from app.routes.auth import UserOut, user_out

router = APIRouter(prefix="/api/v1", tags=["me"])


@router.get("/me", response_model=UserOut)
def me(user: CurrentUser) -> UserOut:
    """Return the signed-in user."""
    return user_out(user)
