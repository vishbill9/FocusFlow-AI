"""/api/v1/ai: session summary and coach chat (aggregates and user text only)."""

import uuid
from typing import Annotated

from fastapi import APIRouter, HTTPException, Request
from pydantic import BaseModel, Field, StringConstraints

from app import ratelimit
from app.ai import prompts, service, templates
from app.deps import CurrentUser
from app.schemas import SessionAggregate, Strict

router = APIRouter(prefix="/api/v1/ai", tags=["ai"])

DISCLAIMER = "Wellness guidance only, not medical advice."


class SummaryIn(Strict):
    """Summary request."""

    session: SessionAggregate
    session_id: uuid.UUID | None = None
    recent: Annotated[list[SessionAggregate], Field(max_length=7, default_factory=list)]


class SummaryOut(BaseModel):
    """Summary answer; `template` means no model wrote it."""

    headline: str
    observations: list[str]
    suggestions: list[str]
    ai_made: bool
    template: bool
    model: str | None
    fallback_used: bool
    disclaimer: str = DISCLAIMER


class ChatIn(Strict):
    """Chat request."""

    message: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=800)]
    context: SessionAggregate | None = None


class ChatOut(BaseModel):
    """Chat answer."""

    reply: str
    ai_made: bool
    template: bool
    model: str | None
    fallback_used: bool
    disclaimer: str = DISCLAIMER


def _guard(user: CurrentUser, request: Request) -> None:
    if not service.has_ai_consent(user.id):
        raise HTTPException(403, "consent_required")
    cfg = service.load_config()
    if not cfg.ai_enabled:
        raise HTTPException(503, "ai_disabled")
    ratelimit.hit(
        f"ai:ip:{ratelimit.client_ip(request)}", limit=cfg.per_ip_daily_ai, window_sec=86400
    )


@router.post("/session-summary", response_model=SummaryOut)
def session_summary(body: SummaryIn, user: CurrentUser, request: Request) -> SummaryOut:
    """AI summary of one session, or a plain template if the AI can't answer."""
    _guard(user, request)
    session = body.session.model_dump(mode="json")
    recent = [r.model_dump(mode="json") for r in body.recent]
    try:
        outcome = service.run(
            "session_summary",
            user.id,
            prompts.summary_prompt(session, recent),
            service.parse_summary,
        )
    except service.AiDisabled:
        raise HTTPException(503, "ai_disabled") from None
    except service.LimitReached as exc:
        raise HTTPException(429, str(exc.args[0])) from None
    if outcome.value is None:
        return SummaryOut(
            **templates.summary(session),
            ai_made=False,
            template=True,
            model=None,
            fallback_used=True,
        )
    service.save_output(user.id, body.session_id, "session_summary", outcome.value)
    return SummaryOut(
        **outcome.value,
        ai_made=True,
        template=False,
        model=outcome.model,
        fallback_used=outcome.fallback_used,
    )


@router.post("/coach-chat", response_model=ChatOut)
def coach_chat(body: ChatIn, user: CurrentUser, request: Request) -> ChatOut:
    """One coach reply, or a fixed message if the AI can't answer."""
    _guard(user, request)
    context = body.context.model_dump(mode="json") if body.context else None
    try:
        outcome = service.run(
            "coach_chat",
            user.id,
            prompts.chat_prompt(body.message, context),
            service.parse_chat,
        )
    except service.AiDisabled:
        raise HTTPException(503, "ai_disabled") from None
    except service.LimitReached as exc:
        raise HTTPException(429, str(exc.args[0])) from None
    if outcome.value is None:
        return ChatOut(
            reply=templates.CHAT_FALLBACK,
            ai_made=False,
            template=True,
            model=None,
            fallback_used=True,
        )
    return ChatOut(
        reply=outcome.value,
        ai_made=True,
        template=False,
        model=outcome.model,
        fallback_used=outcome.fallback_used,
    )
