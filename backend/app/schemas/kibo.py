"""Pydantic v2 schemas for Kibo AI Companion conversations and messages."""

from __future__ import annotations

import uuid
from datetime import datetime
from typing import Any

from pydantic import BaseModel, ConfigDict, Field


class KiboConversationCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    context_type: str = Field("kibo_companion", description="Conversation context scope")
    title: str | None = Field(None, max_length=120)


class KiboMessageCreate(BaseModel):
    model_config = ConfigDict(extra="forbid")

    content: str = Field(..., min_length=1, max_length=2000)


class KiboMessageResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    conversation_id: uuid.UUID
    role: str
    author_origin: str
    content: str
    token_count: int | None = None
    latency_ms: int | None = None
    metadata_json: dict[str, Any] | None = None
    created_at: datetime


class KiboConversationSummaryResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: uuid.UUID
    user_id: uuid.UUID
    context_type: str
    title: str | None = None
    provider_name: str
    model_name: str | None = None
    is_archived: bool
    last_message_at: datetime | None = None
    created_at: datetime
    updated_at: datetime


class KiboConversationDetailResponse(KiboConversationSummaryResponse):
    messages: list[KiboMessageResponse] = []


class KiboSendMessageResponse(BaseModel):
    conversation_id: uuid.UUID
    user_message: KiboMessageResponse
    assistant_message: KiboMessageResponse
    is_mock_response: bool = False
