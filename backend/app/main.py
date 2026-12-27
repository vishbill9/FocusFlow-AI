"""FastAPI application factory."""

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.config import get_settings
from app.errors import install_error_handlers
from app.logging import configure_logging
from app.middleware import RequestContextMiddleware
from app.routes import admin, ai, auth, health, me, sessions


def create_app() -> FastAPI:
    """Build the app. Docs UI is off in prod; OpenAPI JSON stays under /api/v1."""
    settings = get_settings()
    configure_logging(settings.log_level)
    app = FastAPI(
        title="FocusFlow AI API",
        version=settings.release,
        docs_url=None if settings.is_prod else "/docs",
        redoc_url=None,
        openapi_url="/api/v1/openapi.json",
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
        allow_headers=["Authorization", "Content-Type", "X-Request-ID"],
    )
    app.add_middleware(RequestContextMiddleware)
    install_error_handlers(app)
    app.include_router(health.router)
    app.include_router(auth.router)
    app.include_router(me.router)
    app.include_router(sessions.router)
    app.include_router(ai.router)
    app.include_router(admin.router)
    return app


app = create_app()
