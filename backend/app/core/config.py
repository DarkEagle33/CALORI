"""Application settings loaded from environment variables."""

from functools import lru_cache
from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Strongly-typed application configuration."""

    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        case_sensitive=True,
        extra="ignore",
    )

    # Application metadata
    APP_NAME: str = "CALORI API"
    APP_ENV: str = "development"
    APP_VERSION: str = "0.1.0"
    DEBUG: bool = True
    API_V1_PREFIX: str = "/api/v1"
    CORS_ORIGINS: list[str] = Field(
        default_factory=lambda: ["http://localhost:3000", "http://localhost:8000"]
    )

    # PostgreSQL / SQLAlchemy 2.0 Async & Sync URLs (placeholder defaults; not connected until configured)
    DATABASE_URL: str = (
        "postgresql+asyncpg://postgres:placeholder@localhost:5432/calori_dev"
    )
    DATABASE_SYNC_URL: str = (
        "postgresql+psycopg://postgres:placeholder@localhost:5432/calori_dev"
    )

    # Supabase & Auth JWT Settings (Backend-only secrets are kept server-side; repr=False prevents secret logging)
    SUPABASE_URL: str = ""
    SUPABASE_ANON_KEY: str = Field(default="", repr=False)
    SUPABASE_SERVICE_ROLE_KEY: str = Field(default="", repr=False)
    SUPABASE_JWT_SECRET: str = Field(default="", repr=False)
    SUPABASE_JWT_AUDIENCE: str = "authenticated"
    SUPABASE_JWT_ISSUER: str = ""
    SUPABASE_JWKS_URL: str = ""
    SUPABASE_JWT_ALGORITHMS: list[str] = Field(
        default_factory=lambda: ["ES256", "RS256"]
    )
    SUPABASE_JWT_ALLOW_LEGACY_HS256: bool = False
    SUPABASE_JWKS_CACHE_MAX_KEYS: int = Field(default=16, ge=1, le=256)
    SUPABASE_JWKS_CACHE_TTL_SECONDS: int = Field(default=300, ge=1, le=86400)
    SUPABASE_JWKS_TIMEOUT_SECONDS: float = Field(default=5.0, gt=0.0, le=30.0)

    @property
    def expected_jwt_issuer(self) -> str:
        """Return the expected JWT `iss` claim (`{SUPABASE_URL}/auth/v1`)."""
        if self.SUPABASE_JWT_ISSUER.strip():
            return self.SUPABASE_JWT_ISSUER.strip().rstrip("/")
        base_url = self.SUPABASE_URL.strip().rstrip("/")
        if not base_url:
            return ""
        return f"{base_url}/auth/v1"

    @property
    def jwks_url(self) -> str:
        """Return the Supabase JWKS endpoint (`{SUPABASE_URL}/auth/v1/.well-known/jwks.json`)."""
        if self.SUPABASE_JWKS_URL.strip():
            return self.SUPABASE_JWKS_URL.strip()
        issuer = self.expected_jwt_issuer
        if not issuer:
            return ""
        return f"{issuer}/.well-known/jwks.json"


@lru_cache
def get_settings() -> Settings:
    """Return a cached instance of application settings."""
    return Settings()
