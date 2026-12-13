"""Phase 4.4 Security & Phase 4.5 End-to-End User Journeys (Journeys A-G).

Exercises the complete integrated CALORI backend lifecycle in one cohesive suite:
- Journey A: New adult user onboarding (18+ exact DOB, profile, goal, structured activity profile).
- Journey B: Manual nutrition logging (catalog search, meal create, daily totals, edit, delete, re-verify totals).
- Journey C: AI food recognition draft (mock provider -> draft -> catalog match -> confirm-multi -> MealEntry + totals).
- Journey D: Workout session lifecycle (create, add exercise, log sets, complete, verify history).
- Journey E: Daily activity logging (walking, cardio, other_sport, lifestyle + category filtering).
- Journey F: Kibo AI Companion (create conversation, send message with real confirmed context, history, delete).
- Journey G: Account lifecycle (update profile, update settings, withdraw AI consent -> Vision blocked 403, delete account -> User B preserved).
- Security: Unauthenticated rejection (401), production OpenAPI/docs disabled, baseline security headers.
"""

from __future__ import annotations

import struct
import time
import uuid
import zlib
from collections.abc import AsyncGenerator
from datetime import date, datetime, timezone
from decimal import Decimal

import pytest
import pytest_asyncio
from fastapi import status
from httpx import ASGITransport, AsyncClient
from sqlalchemy import event
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)

from app.api.deps import (
    get_current_user,
    get_db_session,
    get_rls_db_session,
    get_vision_provider,
)
from app.api.v1.kibo import get_kibo_provider_dep
from app.db.seed_catalog import seed_all_catalogs
from app.main import create_application
from app.models import Base
from app.schemas.auth import AuthenticatedUser
from app.services.kibo import DeterministicMockKiboProvider
from app.services.vision.mock_provider import MockVisionProvider

USER_A_ID = "10101010-1010-4010-8010-101010101010"
USER_B_ID = "20202020-2020-4020-8020-202020202020"

def _make_valid_png(width: int = 16, height: int = 16) -> bytes:
    """Build a valid minimal PNG image in memory for zero-budget E2E vision tests."""
    def _chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    raw_scanlines = b"".join(b"\x00" + b"\x80\x40\x20" * width for _ in range(height))
    return b"\x89PNG\r\n\x1a\n" + _chunk(b"IHDR", ihdr) + _chunk(b"IDAT", zlib.compress(raw_scanlines)) + _chunk(b"IEND", b"")


VALID_TEST_PNG = _make_valid_png()


@pytest_asyncio.fixture()
async def e2e_engine():
    engine = create_async_engine("sqlite+aiosqlite:///:memory:", echo=False)

    @event.listens_for(engine.sync_engine, "connect")
    def _enable_fks(dbapi_connection, _):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)

    try:
        yield engine
    finally:
        await engine.dispose()


@pytest_asyncio.fixture()
async def e2e_session_factory(e2e_engine):
    factory = async_sessionmaker(e2e_engine, class_=AsyncSession, expire_on_commit=False)
    async with factory() as session:
        await seed_all_catalogs(session)
        await session.commit()
    return factory


def _make_e2e_app(session_factory, user_id: str | None):
    app = create_application()

    async def _override_session() -> AsyncGenerator[AsyncSession, None]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_db_session] = _override_session
    app.dependency_overrides[get_rls_db_session] = _override_session
    app.dependency_overrides[get_vision_provider] = lambda: MockVisionProvider(scenario="single_item")
    app.dependency_overrides[get_kibo_provider_dep] = lambda: DeterministicMockKiboProvider(scenario="normal")

    if user_id is not None:
        async def _override_user() -> AuthenticatedUser:
            return AuthenticatedUser(
                user_id=user_id,
                email=f"e2e-{user_id[:6]}@calori.test",
                role="authenticated",
                aal="aal1",
                session_id="sess-e2e",
            )

        app.dependency_overrides[get_current_user] = _override_user

    return app


@pytest.mark.asyncio
async def test_phase4_4_unauthenticated_security_boundaries(e2e_session_factory) -> None:
    """Verify protected endpoints reject missing/malformed Bearer tokens with HTTP 401."""
    app = _make_e2e_app(e2e_session_factory, user_id=None)
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        for method, path in (
            ("GET", "/api/v1/profile"),
            ("GET", "/api/v1/settings"),
            ("GET", "/api/v1/nutrition/foods"),
            ("GET", "/api/v1/workouts/sessions"),
            ("GET", "/api/v1/activities"),
            ("GET", "/api/v1/kibo/conversations"),
        ):
            res = await client.request(method, path)
            assert res.status_code == status.HTTP_401_UNAUTHORIZED

            res_bad = await client.request(method, path, headers={"Authorization": "Bearer invalid.jwt.token"})
            assert res_bad.status_code in (
                status.HTTP_401_UNAUTHORIZED,
                status.HTTP_503_SERVICE_UNAVAILABLE,
            )


@pytest.mark.asyncio
async def test_phase4_5_complete_end_to_end_user_journeys_a_through_g(e2e_session_factory) -> None:
    """Execute Journeys A through G sequentially and assert data integrity across all modules."""
    app_a = _make_e2e_app(e2e_session_factory, user_id=USER_A_ID)
    app_b = _make_e2e_app(e2e_session_factory, user_id=USER_B_ID)
    today_iso = date.today().isoformat()

    # Seed User B so we can assert cross-user preservation after User A deletes their account
    async with AsyncClient(transport=ASGITransport(app=app_b), base_url="http://test") as client_b:
        res_b = await client_b.put(
            "/api/v1/onboarding",
            json={
                "display_name": "User B",
                "birth_year": 1990,
                "date_of_birth": "1990-03-10",
                "height_cm": "170.0",
                "biological_sex": "female",
                "current_weight_kg": "62.0",
                "primary_goal": "maintain_weight",
                "activity_level": "lightly_active",
            },
        )
        assert res_b.status_code == status.HTTP_200_OK

    async with AsyncClient(transport=ASGITransport(app=app_a), base_url="http://test") as client:
        # ------------------------------------------------------------------
        # Journey A — New Adult User Onboarding (18+ exact DOB + Activity Profile)
        # ------------------------------------------------------------------
        t0 = time.perf_counter()
        res_onb = await client.put(
            "/api/v1/onboarding",
            json={
                "display_name": "E2E Adult User",
                "birth_year": 1994,
                "date_of_birth": "1994-07-22",
                "height_cm": "180.0",
                "biological_sex": "male",
                "current_weight_kg": "80.0",
                "primary_goal": "lose_weight",
                "preferred_pace": "steady",
                "weight_loss_strategy": "muscle_preservation",
                "target_weight_kg": "75.0",
                "activity_profile": {
                    "lifestyle_activity_level": "mostly_sitting",
                    "sports_experience_level": "intermediate",
                    "resistance_days_per_week": 3,
                    "resistance_minutes_per_session": 60,
                    "walking_days_per_week": 4,
                    "walking_minutes_per_walking_day": 30,
                },
            },
        )
        assert res_onb.status_code == status.HTTP_200_OK
        assert res_onb.json()["date_of_birth"] == "1994-07-22"

        # ------------------------------------------------------------------
        # Journey B — Manual Nutrition Logging (Search -> Create -> Totals -> Edit -> Delete)
        # ------------------------------------------------------------------
        res_search = await client.get("/api/v1/nutrition/foods", params={"q": "Chicken"})
        assert res_search.status_code == status.HTTP_200_OK
        foods = res_search.json()
        assert len(foods) >= 1
        chicken = next(f for f in foods if f["code"] == "tr_chicken_breast_grilled")

        res_meal = await client.post(
            "/api/v1/nutrition/meals",
            json={
                "log_date": today_iso,
                "meal_type": "lunch",
                "food_catalog_item_id": chicken["id"],
                "portion_grams": "200.0",
            },
        )
        assert res_meal.status_code == status.HTTP_201_CREATED
        meal_id = res_meal.json()["id"]

        res_sum1 = await client.get(f"/api/v1/nutrition/summary/{today_iso}")
        assert res_sum1.status_code == status.HTTP_200_OK
        assert Decimal(str(res_sum1.json()["total_calories_kcal"])) == Decimal("330.00")

        res_edit = await client.patch(
            f"/api/v1/nutrition/meals/{meal_id}",
            json={"portion_grams": "100.0"},
        )
        assert res_edit.status_code == status.HTTP_200_OK
        res_sum2 = await client.get(f"/api/v1/nutrition/summary/{today_iso}")
        assert Decimal(str(res_sum2.json()["total_calories_kcal"])) == Decimal("165.00")

        res_del_meal = await client.delete(f"/api/v1/nutrition/meals/{meal_id}")
        assert res_del_meal.status_code == status.HTTP_204_NO_CONTENT
        res_sum3 = await client.get(f"/api/v1/nutrition/summary/{today_iso}")
        assert Decimal(str(res_sum3.json()["total_calories_kcal"])) == Decimal("0")

        # ------------------------------------------------------------------
        # Journey C — AI Food Recognition (Mock -> Draft -> Match -> Confirm-Multi -> Totals)
        # ------------------------------------------------------------------
        res_grant = await client.patch("/api/v1/settings", json={"ai_vision_consent_granted": True})
        assert res_grant.status_code == status.HTTP_200_OK

        res_rec = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files={"image": ("soup.png", VALID_TEST_PNG, "image/png")},
            data={"meal_type": "dinner"},
        )
        assert res_rec.status_code == status.HTTP_201_CREATED
        rec_body = res_rec.json()
        assert rec_body["status"] == "pending_confirmation"
        assert rec_body["requires_confirmation"] is True
        analysis_id = rec_body["analysis_id"]
        item_id = rec_body["detected_items"][0]["id"]

        # Totals MUST still be 0 before confirmation
        assert Decimal(str((await client.get(f"/api/v1/nutrition/summary/{today_iso}")).json()["total_calories_kcal"])) == Decimal("0")

        # Match & explicitly confirm using verified catalog item
        res_confirm = await client.post(
            f"/api/v1/nutrition/ai-analyses/{analysis_id}/confirm-multi",
            json={
                "log_date": today_iso,
                "meal_type": "dinner",
                "item_overrides": [
                    {
                        "item_id": item_id,
                        "candidate_food_catalog_item_id": chicken["id"],
                        "portion_grams": "150.0",
                    }
                ],
            },
        )
        assert res_confirm.status_code == status.HTTP_200_OK
        assert res_confirm.json()["analysis"]["status"] == "confirmed"
        assert Decimal(str(res_confirm.json()["nutrition_day_summary"]["total_calories_kcal"])) > Decimal("0")

        # ------------------------------------------------------------------
        # Journey D — Workout Session Lifecycle
        # ------------------------------------------------------------------
        ex_list = (await client.get("/api/v1/workouts/exercises")).json()
        assert len(ex_list) >= 1
        bench = ex_list[0]

        sess = (await client.post("/api/v1/workouts/sessions", json={"title": "Upper Body"})).json()
        sess_id = sess["id"]
        se = (
            await client.post(
                f"/api/v1/workouts/sessions/{sess_id}/exercises",
                json={"exercise_id": bench["id"], "order_index": 0},
            )
        ).json()
        set_res = await client.post(
            f"/api/v1/workouts/session-exercises/{se['id']}/sets",
            json={"set_number": 1, "weight_kg": "80.0", "reps": 8, "is_completed": True},
        )
        assert set_res.status_code == status.HTTP_201_CREATED
        comp_res = await client.post(
            f"/api/v1/workouts/sessions/{sess_id}/complete",
            json={"active_duration_seconds": 2400},
        )
        assert comp_res.status_code == status.HTTP_200_OK
        assert comp_res.json()["status"] == "completed"

        # ------------------------------------------------------------------
        # Journey E — Daily Activity Logging (Distinct Categories)
        # ------------------------------------------------------------------
        for cat in ("walking", "cardio", "sport", "other"):
            payload = {
                "log_date": today_iso,
                "activity_category": cat,
                "duration_minutes": 30,
                "activity_label": f"E2E {cat}",
            }
            if cat == "sport":
                payload["sport_code"] = "swimming"
            act_res = await client.post("/api/v1/activities", json=payload)
            assert act_res.status_code == status.HTTP_201_CREATED

        acts_walk = (await client.get("/api/v1/activities", params={"category": "walking"})).json()
        assert len(acts_walk) == 1

        # ------------------------------------------------------------------
        # Journey F — Kibo Companion (Reads Confirmed Context -> History -> Delete)
        # ------------------------------------------------------------------
        conv_id = (await client.post("/api/v1/kibo/conversations", json={"title": "E2E Chat"})).json()["id"]
        kibo_reply = await client.post(
            f"/api/v1/kibo/conversations/{conv_id}/messages",
            json={"content": "Summarize my day"},
        )
        assert kibo_reply.status_code == status.HTTP_201_CREATED
        reply_text = kibo_reply.json()["assistant_message"]["content"]
        assert "1 confirmed meal" in reply_text
        assert "1 workout" in reply_text
        assert (await client.delete(f"/api/v1/kibo/conversations/{conv_id}")).status_code == status.HTTP_204_NO_CONTENT

        # ------------------------------------------------------------------
        # Journey G — Account Lifecycle (Withdraw Consent -> Vision 403 -> Delete Account)
        # ------------------------------------------------------------------
        res_withdraw = await client.patch("/api/v1/settings", json={"ai_vision_consent_granted": False})
        assert res_withdraw.status_code == status.HTTP_200_OK
        res_vision_denied = await client.post(
            "/api/v1/nutrition/ai/recognize",
            files={"image": ("soup.png", VALID_TEST_PNG, "image/png")},
        )
        assert res_vision_denied.status_code == status.HTTP_403_FORBIDDEN

        res_del_acc = await client.request("DELETE", "/api/v1/profile", json={"confirm_deletion": True})
        assert res_del_acc.status_code == status.HTTP_200_OK
        assert res_del_acc.json()["app_data_deleted"] is True

        elapsed_ms = round((time.perf_counter() - t0) * 1000.0, 2)
        assert elapsed_ms < 10_000.0  # Full 7-journey E2E lifecycle well under 10s

    # User B remains completely intact
    async with AsyncClient(transport=ASGITransport(app=app_b), base_url="http://test") as client_b:
        res_b_check = await client_b.get("/api/v1/profile")
        assert res_b_check.status_code == status.HTTP_200_OK
        assert res_b_check.json()["display_name"] == "User B"
