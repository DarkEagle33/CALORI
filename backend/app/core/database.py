"""SQLAlchemy 2.0 asynchronous engine, session factory, and RLS context helpers."""

from collections.abc import AsyncGenerator
from sqlalchemy import text
from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.core.config import get_settings

settings = get_settings()

# Optional asyncpg connection arguments for Supabase Supavisor / PgBouncer
# transaction-mode pooling (port 6543), where prepared statement caching must
# be disabled (`statement_cache_size = 0`) to avoid DuplicatePreparedStatementError.
_asyncpg_connect_args: dict[str, object] = (
    {"statement_cache_size": 0}
    if settings.DB_POOL_DISABLE_PREPARED_STATEMENTS
    else {}
)

# SQLAlchemy 2.0 AsyncEngine (lazy connection: does not open a socket until a query runs).
# Note: `echo` is bound to `settings.DB_ECHO` (default False), never `settings.DEBUG`,
# so SQL bind parameters and user PII are never logged to stdout by default.
engine: AsyncEngine = create_async_engine(
    settings.DATABASE_URL,
    echo=settings.DB_ECHO,
    pool_size=settings.DB_POOL_SIZE,
    max_overflow=settings.DB_MAX_OVERFLOW,
    pool_pre_ping=True,
    pool_recycle=300,
    pool_timeout=30,
    connect_args=_asyncpg_connect_args,
    future=True,
)

AsyncSessionLocal = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,
    autoflush=False,
)


async def get_db_session() -> AsyncGenerator[AsyncSession, None]:
    """FastAPI dependency yielding an asynchronous SQLAlchemy 2.0 session."""
    async with AsyncSessionLocal() as session:
        yield session


async def apply_supabase_rls_context(
    session: AsyncSession,
    user_id: str,
    role: str = "authenticated",
) -> None:
    """Prepare the transaction-local PostgreSQL session context for Supabase Row Level Security (RLS).

    When executing queries on behalf of an authenticated Supabase user over a direct PostgreSQL
    connection pool, setting `request.jwt.claim.sub` and `request.jwt.claim.role` enables
    PostgreSQL RLS policies (such as `auth.uid() = user_id`) to evaluate accurately.
    """
    bind = session.get_bind()
    if bind is not None and bind.dialect.name == "postgresql":
        await session.execute(
            text(
                "SELECT set_config('request.jwt.claim.sub', :sub, true), "
                "set_config('request.jwt.claim.role', :role, true)"
            ),
            {"sub": user_id, "role": role},
        )
