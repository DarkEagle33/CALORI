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

# SQLAlchemy 2.0 AsyncEngine (lazy connection: does not open a socket until a query runs)
engine: AsyncEngine = create_async_engine(
    settings.DATABASE_URL,
    echo=settings.DEBUG,
    pool_pre_ping=True,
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
    await session.execute(
        text("SELECT set_config('request.jwt.claim.sub', :sub, true)"),
        {"sub": user_id},
    )
    await session.execute(
        text("SELECT set_config('request.jwt.claim.role', :role, true)"),
        {"role": role},
    )
