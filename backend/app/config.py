"""Settings read from the environment (see .env.example)."""

from functools import lru_cache

from pydantic import Field, SecretStr, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict

MIN_SECRET_LEN = 32


class Settings(BaseSettings):
    """Application settings. Secrets come only from the environment."""

    model_config = SettingsConfigDict(env_prefix="FF_", env_file=".env", extra="ignore")

    env: str = Field(default="dev", pattern="^(dev|test|prod)$")
    database_url: str = "postgresql+psycopg://focusflow:focusflow@localhost:5432/focusflow"
    release: str = "dev"
    cors_origins: list[str] = Field(default_factory=list)
    log_level: str = "INFO"
    jwt_secret: SecretStr = SecretStr("dev-only-secret-change-me-dev-only-secret")
    access_ttl_min: int = Field(default=15, ge=1, le=60)
    refresh_ttl_days: int = Field(default=7, ge=1, le=30)
    # AI coach. Keys only from the server environment, never the app (H-SEC-2).
    ollama_api_key: SecretStr | None = None
    ollama_base_url: str = "https://ollama.com"
    openrouter_api_key: SecretStr | None = None
    openrouter_base_url: str = "https://openrouter.ai/api/v1"

    @model_validator(mode="after")
    def _prod_needs_real_secret(self) -> "Settings":
        secret = self.jwt_secret.get_secret_value()
        if self.env == "prod" and (len(secret) < MIN_SECRET_LEN or secret.startswith("dev-only")):
            raise ValueError("FF_JWT_SECRET must be set to 32+ random characters in prod")
        return self

    @property
    def is_prod(self) -> bool:
        """True on the live deployment."""
        return self.env == "prod"


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return the cached settings object."""
    return Settings()
