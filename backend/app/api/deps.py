"""Reusable FastAPI dependencies for database sessions, RLS context, and auth."""

from collections.abc import AsyncGenerator
from typing import Annotated
from fastapi import Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import Settings, get_settings
from app.core.database import apply_supabase_rls_context, get_db_session
from app.core.security import get_current_user
from app.schemas.auth import AuthenticatedUser

SettingsDep = Annotated[Settings, Depends(get_settings)]
DbSessionDep = Annotated[AsyncSession, Depends(get_db_session)]
CurrentUserDep = Annotated[AuthenticatedUser, Depends(get_current_user)]


async def get_rls_db_session(
    session: DbSessionDep,
    current_user: CurrentUserDep,
) -> AsyncGenerator[AsyncSession, None]:
    """Yield an AsyncSession with Supabase PostgreSQL RLS claims pre-applied."""
    user_id = current_user.user_id.strip()
    role = current_user.role.strip() if current_user.role else "authenticated"
    if not user_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user context is missing a valid subject identifier.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    await apply_supabase_rls_context(
        session=session,
        user_id=user_id,
        role=role,
    )
    yield session


RlsDbSessionDep = Annotated[AsyncSession, Depends(get_rls_db_session)]

# Vision recognition dependencies
from app.services.vision import get_vision_provider, get_vision_rate_limiter  # noqa: E402
