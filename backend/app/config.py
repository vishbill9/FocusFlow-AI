"""Settings read from the environment (see .env.example)."""

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings. Secrets come only from the environment."""

    model_config = SettingsConfigDict(env_prefix="FF_", env_file=".env", extra="ignore")

    env: str = Field(default="dev", pattern="^(dev|test|prod)$")
    database_url: str = "postgresql+psycopg://focusflow:focusflow@localhost:5432/focusflow"
    release: str = "dev"
    cors_origins: list[str] = Field(default_factory=list)
    log_level: str = "INFO"

    @property
    def is_prod(self) -> bool:
        """True on the live deployment."""
        return self.env == "prod"


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return the cached settings object."""
    return Settings()
