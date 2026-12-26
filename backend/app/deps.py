"""Shared route dependencies."""

import uuid
from typing import Annotated

from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.security import decode_access_token
from app.services import auth
from app.services.auth import User

_bearer = HTTPBearer(auto_error=False)


def current_user(
    creds: Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)],
) -> User:
    """Return the signed-in user or raise 401."""
    claims = decode_access_token(creds.credentials) if creds else None
    if claims is None:
        raise HTTPException(401, "not_authenticated", headers={"WWW-Authenticate": "Bearer"})
    try:
        user_id = uuid.UUID(str(claims["sub"]))
    except ValueError:
        raise HTTPException(401, "not_authenticated") from None
    user = auth.get_user(user_id)
    if user is None:
        raise HTTPException(401, "not_authenticated")
    return user


CurrentUser = Annotated[User, Depends(current_user)]
