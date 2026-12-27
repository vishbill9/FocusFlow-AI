"""/api/v1/me: profile, consents, export and deletion for the signed-in user."""

from typing import Any

from fastapi import APIRouter, HTTPException, Response

from app.deps import CurrentUser
from app.routes.auth import UserOut, user_out
from app.schemas import ConsentIn, ConsentOut, MePatch
from app.services import account, auth

router = APIRouter(prefix="/api/v1/me", tags=["me"])


@router.get("", response_model=UserOut)
def me(user: CurrentUser) -> UserOut:
    """Return the signed-in user."""
    return user_out(user)


@router.patch("", response_model=UserOut)
def patch_me(body: MePatch, user: CurrentUser) -> UserOut:
    """Change display name or the cloud-sync switch."""
    account.update_profile(user.id, body)
    fresh = auth.get_user(user.id)
    assert fresh is not None
    return user_out(fresh)


@router.post("/consents", status_code=201, response_model=ConsentOut)
def add_consent(body: ConsentIn, user: CurrentUser) -> ConsentOut:
    """Record a consent choice."""
    return ConsentOut.model_validate(account.add_consent(user.id, body))


@router.get("/consents", response_model=list[ConsentOut])
def consents(user: CurrentUser) -> list[ConsentOut]:
    """Latest choice per consent kind."""
    return [ConsentOut.model_validate(c) for c in account.latest_consents(user.id)]


@router.get("/export")
def export(user: CurrentUser) -> dict[str, Any]:
    """All server-side data for this user as JSON."""
    return account.export(user.id)


@router.delete("", status_code=202, response_class=Response)
def delete_me(user: CurrentUser) -> Response:
    """Delete the account: sign-in stops now; data is removed within 7 days."""
    try:
        account.request_deletion(user.id)
    except account.DemoAccount:
        raise HTTPException(403, "demo_account") from None
    return Response(status_code=202)
