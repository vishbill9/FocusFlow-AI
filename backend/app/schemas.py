"""Request and response models shared by routes (strict: unknown fields rejected)."""

import uuid
from datetime import datetime
from typing import Annotated, Literal, Self

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, StringConstraints, model_validator

Pulse = Annotated[float, Field(ge=30, le=220)]
Breath = Annotated[float, Field(ge=4, le=60)]
SMALL = Annotated[int, Field(ge=0, le=1000)]


class Strict(BaseModel):
    """Base for request bodies (H-SEC-3). JSON strings parse to datetimes and UUIDs."""

    model_config = ConfigDict(extra="forbid")


class SessionAggregate(Strict):
    """Per-session aggregates only; never per-reading vitals (docs/DATABASE_SCHEMA.md)."""

    started_at: AwareDatetime
    ended_at: AwareDatetime
    target_min: Annotated[int, Field(ge=1, le=180)]
    focus_sec: Annotated[int, Field(ge=0, le=180 * 60 + 3600)]
    breaks_taken: SMALL = 0
    cues_shown: SMALL = 0
    cues_accepted: SMALL = 0
    valid_readings: Annotated[int, Field(ge=0, le=100_000)] = 0
    pulse_mean: Pulse | None = None
    pulse_min: Pulse | None = None
    pulse_max: Pulse | None = None
    breath_mean: Breath | None = None
    breath_min: Breath | None = None
    breath_max: Breath | None = None
    hrv_rmssd_mean: Annotated[float, Field(ge=0, le=500)] | None = None
    blink_per_min: Annotated[float, Field(ge=0, le=120)] | None = None
    used_demo_mode: bool

    @model_validator(mode="after")
    def _consistent(self) -> Self:
        if self.ended_at < self.started_at:
            raise ValueError("ended_at is before started_at")
        if self.cues_accepted > self.cues_shown:
            raise ValueError("cues_accepted is more than cues_shown")
        for name in ("pulse", "breath"):
            lo, mid, hi = (getattr(self, f"{name}_{k}") for k in ("min", "mean", "max"))
            present = [v for v in (lo, mid, hi) if v is not None]
            if present and len(present) != 3:  # noqa: PLR2004 - min, mean, max
                raise ValueError(f"{name}_min, _mean and _max go together")
            if present and not lo <= mid <= hi:
                raise ValueError(f"{name}_min <= {name}_mean <= {name}_max is required")
        return self


class SessionOut(SessionAggregate):
    """A stored session."""

    model_config = ConfigDict(extra="ignore")
    id: uuid.UUID
    created_at: datetime


class SessionList(BaseModel):
    """Page of sessions, newest first."""

    items: list[SessionOut]


ConsentKind = Literal["camera_processing", "cloud_sync", "ai_coach", "sdk_telemetry"]


class ConsentIn(Strict):
    """A consent choice."""

    kind: ConsentKind
    version: Annotated[str, StringConstraints(min_length=1, max_length=20)]
    granted: bool


class ConsentOut(ConsentIn):
    """A recorded consent choice."""

    model_config = ConfigDict(extra="ignore")
    created_at: datetime


class MePatch(Strict):
    """Profile changes."""

    display_name: (
        Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=60)] | None
    ) = None
    cloud_sync_enabled: bool | None = None


ModelName = Annotated[str, StringConstraints(pattern=r"^[a-z0-9][a-z0-9._:-]{1,63}$")]


class AdminConfigPatch(Strict):
    """Fields an admin may change; anything else is rejected."""

    ai_enabled: bool | None = None
    provider: Literal["ollama_cloud", "openrouter"] | None = None
    primary_model: ModelName | None = None
    fallback_model: ModelName | None = None
    ai_timeout_ms: Annotated[int, Field(ge=2000, le=60000)] | None = None
    per_user_daily_ai: Annotated[int, Field(ge=0, le=500)] | None = None
    per_ip_daily_ai: Annotated[int, Field(ge=0, le=2000)] | None = None
    monthly_budget_usd: Annotated[float, Field(ge=0, le=1000)] | None = None
    monthly_request_cap: Annotated[int, Field(ge=0, le=100000)] | None = None

    @model_validator(mode="after")
    def _no_nulls(self) -> Self:
        if any(getattr(self, k) is None for k in self.model_fields_set):
            raise ValueError("fields may be left out but not set to null")
        return self
