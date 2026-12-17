"""FastAPI router for Kibo AI Companion (`/api/v1/kibo`)."""

from __future__ import annotations

import uuid
from typing import Annotated

from fastapi import APIRouter, Depends, Header, HTTPException, Query, Response, status

from app.api.deps import CurrentUserDep, RlsDbSessionDep
from app.schemas.kibo import (
    KiboConversationCreate,
    KiboConversationDetailResponse,
    KiboConversationSummaryResponse,
    KiboMessageCreate,
    KiboMessageResponse,
    KiboSendMessageResponse,
)
from app.services.kibo import (
    KiboProvider,
    create_kibo_conversation,
    delete_kibo_conversation,
    get_kibo_conversation,
    get_kibo_provider,
    list_kibo_conversations,
    send_kibo_message,
)

router = APIRouter(prefix="/kibo", tags=["kibo"])


def get_kibo_provider_dep(
    x_user_gemini_api_key: Annotated[str | None, Header(alias="X-User-Gemini-Api-Key")] = None,
) -> KiboProvider:
    """FastAPI dependency returning the configured KiboProvider, honoring optional BYOK user Gemini key."""
    return get_kibo_provider(user_api_key_override=x_user_gemini_api_key)


def _parse_user_uuid(current_user: CurrentUserDep) -> uuid.UUID:
    try:
        return uuid.UUID(current_user.user_id)
    except (ValueError, TypeError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authenticated user token contains an invalid subject UUID.",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc


@router.post(
    "/conversations",
    response_model=KiboConversationSummaryResponse,
    status_code=status.HTTP_201_CREATED,
)
async def create_conversation(
    payload: KiboConversationCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    provider: KiboProvider = Depends(get_kibo_provider_dep),
) -> KiboConversationSummaryResponse:
    user_id = _parse_user_uuid(current_user)
    conv = await create_kibo_conversation(
        session,
        user_id,
        provider=provider,
        context_type=payload.context_type,
        title=payload.title,
    )
    await session.commit()
    return KiboConversationSummaryResponse.model_validate(conv)


@router.get("/conversations", response_model=list[KiboConversationSummaryResponse])
async def list_conversations(
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    include_archived: bool = False,
    limit: Annotated[int, Query(ge=1, le=100)] = 50,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> list[KiboConversationSummaryResponse]:
    user_id = _parse_user_uuid(current_user)
    items = await list_kibo_conversations(
        session,
        user_id,
        include_archived=include_archived,
        limit=limit,
        offset=offset,
    )
    return [KiboConversationSummaryResponse.model_validate(c) for c in items]


@router.get("/conversations/{conversation_id}", response_model=KiboConversationDetailResponse)
async def retrieve_conversation(
    conversation_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> KiboConversationDetailResponse:
    user_id = _parse_user_uuid(current_user)
    conv = await get_kibo_conversation(session, user_id, conversation_id)
    return KiboConversationDetailResponse.model_validate(conv)


@router.post(
    "/conversations/{conversation_id}/messages",
    response_model=KiboSendMessageResponse,
    status_code=status.HTTP_201_CREATED,
)
async def post_message(
    conversation_id: uuid.UUID,
    payload: KiboMessageCreate,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
    provider: KiboProvider = Depends(get_kibo_provider_dep),
) -> KiboSendMessageResponse:
    user_id = _parse_user_uuid(current_user)
    user_msg, assistant_msg = await send_kibo_message(
        session,
        user_id,
        conversation_id,
        payload.content,
        provider=provider,
    )
    await session.commit()
    is_mock = bool((assistant_msg.metadata_json or {}).get("is_mock", False))
    return KiboSendMessageResponse(
        conversation_id=conversation_id,
        user_message=KiboMessageResponse.model_validate(user_msg),
        assistant_message=KiboMessageResponse.model_validate(assistant_msg),
        is_mock_response=is_mock,
    )


@router.delete(
    "/conversations/{conversation_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    response_class=Response,
)
async def remove_conversation(
    conversation_id: uuid.UUID,
    session: RlsDbSessionDep,
    current_user: CurrentUserDep,
) -> Response:
    user_id = _parse_user_uuid(current_user)
    await delete_kibo_conversation(session, user_id, conversation_id)
    await session.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
