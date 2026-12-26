"""/api/v1/auth: register, login, refresh, logout (see docs/API_SPECIFICATION.md)."""

from typing import Annotated, Literal

from fastapi import APIRouter, HTTPException, Request, Response
from pydantic import BaseModel, ConfigDict, EmailStr, StringConstraints

from app import ratelimit
from app.services import auth

router = APIRouter(prefix="/api/v1/auth", tags=["auth"])

Password = Annotated[str, StringConstraints(min_length=12, max_length=128)]
DisplayName = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=60)]
RefreshToken = Annotated[str, StringConstraints(min_length=20, max_length=200)]


class Strict(BaseModel):
    """Base for request bodies: unknown fields are rejected (H-SEC-3)."""

    model_config = ConfigDict(extra="forbid", strict=True)


class RegisterIn(Strict):
    """Register body."""

    email: EmailStr
    password: Password
    display_name: DisplayName


class LoginIn(Strict):
    """Login body."""

    email: EmailStr
    password: Annotated[str, StringConstraints(min_length=1, max_length=128)]


class RefreshIn(Strict):
    """Refresh or logout body."""

    refresh_token: RefreshToken


class UserOut(BaseModel):
    """Public user."""

    id: str
    email: str
    display_name: str
    role: Literal["user", "admin"]
    cloud_sync_enabled: bool


class TokensOut(BaseModel):
    """Token pair."""

    access_token: str
    refresh_token: str
    token_type: Literal["bearer"] = "bearer"  # noqa: S105 - OAuth token type, not a secret


class SessionOut(TokensOut):
    """Tokens plus the signed-in user."""

    user: UserOut


def user_out(user: auth.User) -> UserOut:
    """Map a service user to the response model."""
    return UserOut(
        id=str(user.id),
        email=user.email,
        display_name=user.display_name,
        role="admin" if user.role == "admin" else "user",
        cloud_sync_enabled=user.cloud_sync_enabled,
    )


def _session(user: auth.User, tokens: auth.TokenPair) -> SessionOut:
    return SessionOut(
        user=user_out(user),
        access_token=tokens.access_token,
        refresh_token=tokens.refresh_token,
    )


@router.post("/register", status_code=201, response_model=SessionOut)
def register(body: RegisterIn, request: Request) -> SessionOut:
    """Create an account (5 per hour per IP)."""
    ratelimit.hit(f"register:ip:{ratelimit.client_ip(request)}", limit=5, window_sec=3600)
    try:
        user, tokens = auth.register(body.email.lower(), body.password, body.display_name)
    except auth.EmailTaken:
        raise HTTPException(409, "email_taken") from None
    return _session(user, tokens)


@router.post("/login", response_model=SessionOut)
def login(body: LoginIn, request: Request) -> SessionOut:
    """Sign in (10 tries per 15 minutes per IP and email; 30 per IP)."""
    ip = ratelimit.client_ip(request)
    email = body.email.lower()
    ratelimit.hit(f"login:ip:{ip}", limit=30, window_sec=900)
    ratelimit.hit(f"login:ip-email:{ip}:{email}", limit=10, window_sec=900)
    result = auth.login(email, body.password)
    if result is None:
        raise HTTPException(401, "invalid_credentials")
    return _session(*result)


@router.post("/refresh", response_model=TokensOut)
def refresh(body: RefreshIn, request: Request) -> TokensOut:
    """Swap a refresh token for a new pair; the old one stops working."""
    ratelimit.hit(f"refresh:ip:{ratelimit.client_ip(request)}", limit=60, window_sec=900)
    tokens = auth.refresh(body.refresh_token)
    if tokens is None:
        raise HTTPException(401, "invalid_refresh_token")
    return TokensOut(access_token=tokens.access_token, refresh_token=tokens.refresh_token)


@router.post("/logout", status_code=204, response_class=Response)
def logout(body: RefreshIn) -> Response:
    """Revoke a refresh token."""
    auth.logout(body.refresh_token)
    return Response(status_code=204)
