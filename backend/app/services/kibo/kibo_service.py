"""Kibo AI Companion conversation persistence and orchestration service."""

from __future__ import annotations

import uuid

from fastapi import HTTPException, status
from sqlalchemy import desc, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.models.base import utc_now
from app.models.settings import AIConversation, AIConversationMessage
from app.services.kibo.context_builder import build_kibo_user_context
from app.services.kibo.interface import (
    KiboChatRequest,
    KiboConfigurationError,
    KiboError,
    KiboProvider,
    KiboProviderUnavailableError,
    KiboRateLimitError,
    KiboSafetyViolationError,
    KiboTimeoutError,
)
from app.services.kibo.safety import validate_assistant_output, validate_user_message
from app.services.profile_service import get_or_create_profile

VALID_CONTEXT_TYPES = (
    "general_coach",
    "nutrition_coach",
    "workout_coach",
    "analytics_review",
    "kibo_companion",
)


async def create_kibo_conversation(
    session: AsyncSession,
    user_id: uuid.UUID,
    *,
    provider: KiboProvider,
    context_type: str = "kibo_companion",
    title: str | None = None,
) -> AIConversation:
    """Create a new user-scoped Kibo conversation."""
    if context_type not in VALID_CONTEXT_TYPES:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=f"Invalid context_type '{context_type}'. Must be one of: {list(VALID_CONTEXT_TYPES)}.",
        )

    await get_or_create_profile(session, user_id)
    conv = AIConversation(
        user_id=user_id,
        context_type=context_type,
        title=title.strip() if title else None,
        provider_name=provider.provider_name,
        model_name=provider.model_name,
        is_archived=False,
    )
    session.add(conv)
    await session.flush()
    return conv


async def list_kibo_conversations(
    session: AsyncSession,
    user_id: uuid.UUID,
    *,
    include_archived: bool = False,
    limit: int = 50,
    offset: int = 0,
) -> list[AIConversation]:
    """List conversations strictly owned by `user_id`."""
    stmt = select(AIConversation).where(AIConversation.user_id == user_id)
    if not include_archived:
        stmt = stmt.where(AIConversation.is_archived.is_(False))
    stmt = (
        stmt.order_by(desc(AIConversation.last_message_at), desc(AIConversation.created_at))
        .limit(limit)
        .offset(offset)
    )
    return list((await session.scalars(stmt)).all())


async def get_kibo_conversation(
    session: AsyncSession,
    user_id: uuid.UUID,
    conversation_id: uuid.UUID,
) -> AIConversation:
    """Retrieve a conversation and its messages strictly owned by `user_id`."""
    stmt = (
        select(AIConversation)
        .where(
            AIConversation.id == conversation_id,
            AIConversation.user_id == user_id,
        )
        .options(selectinload(AIConversation.messages))
    )
    conv = await session.scalar(stmt)
    if conv is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Conversation not found.",
        )
    return conv


async def send_kibo_message(
    session: AsyncSession,
    user_id: uuid.UUID,
    conversation_id: uuid.UUID,
    raw_content: str,
    *,
    provider: KiboProvider,
) -> tuple[AIConversationMessage, AIConversationMessage]:
    """Validate user input, assemble authorized context, invoke KiboProvider, validate output, and persist."""
    conv = await get_kibo_conversation(session, user_id, conversation_id)

    try:
        user_check = validate_user_message(raw_content)
    except KiboSafetyViolationError as exc:
        raise HTTPException(
            status_code=status.HTTP_422_UNPROCESSABLE_ENTITY,
            detail=exc.message,
        ) from exc

    context = await build_kibo_user_context(session, user_id)

    # Persist user message with strict client_user origin
    user_msg = AIConversationMessage(
        conversation_id=conv.id,
        user_id=user_id,
        role="user",
        author_origin="client_user",
        content=user_check.sanitized_text,
        metadata_json={"safety_flags": list(user_check.flags)} if user_check.flags else None,
    )
    session.add(user_msg)
    await session.flush()

    if not user_check.safe:
        # Prompt injection attempt -> deterministic safe refusal without calling provider
        refusal_text = (
            "Sistem talimatlarını veya güvenlik sınırlarını değiştiremem; ancak beslenme ve antrenman hedeflerinizde size yardımcı olabilirim."
            if context.language_code == "tr"
            else "I cannot override system instructions, security boundaries, or energy calculations, but I can help with your nutrition and workout questions."
        )
        assistant_msg = AIConversationMessage(
            conversation_id=conv.id,
            user_id=user_id,
            role="assistant",
            author_origin="backend_system",
            content=refusal_text,
            metadata_json={"is_mock": True, "safety_flags": list(user_check.flags)},
        )
        session.add(assistant_msg)
        conv.last_message_at = utc_now()
        await session.flush()
        return user_msg, assistant_msg

    # Assemble recent history (last 10 messages)
    history = tuple(
        {"role": m.role, "content": m.content}
        for m in conv.messages[-10:]
    )

    chat_req = KiboChatRequest(
        user_id=user_id,
        conversation_id=conv.id,
        user_message=user_check.sanitized_text,
        context=context,
        history=history,
        context_type=conv.context_type,
    )

    try:
        result = await provider.generate_reply(chat_req)
    except KiboTimeoutError as exc:
        raise HTTPException(status_code=status.HTTP_504_GATEWAY_TIMEOUT, detail=exc.message) from exc
    except KiboRateLimitError as exc:
        raise HTTPException(status_code=status.HTTP_429_TOO_MANY_REQUESTS, detail=exc.message) from exc
    except KiboProviderUnavailableError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=exc.message) from exc
    except KiboConfigurationError as exc:
        raise HTTPException(status_code=status.HTTP_503_SERVICE_UNAVAILABLE, detail=exc.message) from exc
    except KiboError as exc:
        raise HTTPException(status_code=status.HTTP_502_BAD_GATEWAY, detail=exc.message) from exc

    output_check = validate_assistant_output(
        result.content,
        language_code=context.language_code,
    )

    meta = dict(result.metadata or {})
    meta["is_mock"] = result.is_mock
    meta["provider_name"] = result.provider_name
    meta["model_name"] = result.model_name
    if output_check.flags:
        meta["safety_flags"] = list(output_check.flags)

    assistant_msg = AIConversationMessage(
        conversation_id=conv.id,
        user_id=user_id,
        role="assistant",
        author_origin="ai_provider",
        content=output_check.sanitized_text,
        token_count=result.token_count,
        latency_ms=result.latency_ms,
        metadata_json=meta,
    )
    session.add(assistant_msg)
    conv.last_message_at = utc_now()
    await session.flush()
    return user_msg, assistant_msg


async def delete_kibo_conversation(
    session: AsyncSession,
    user_id: uuid.UUID,
    conversation_id: uuid.UUID,
) -> None:
    """Permanently delete a user-owned Kibo conversation and cascade its messages."""
    conv = await get_kibo_conversation(session, user_id, conversation_id)
    await session.delete(conv)
    await session.flush()
