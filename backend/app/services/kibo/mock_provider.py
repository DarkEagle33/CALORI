"""Deterministic zero-budget mock Kibo provider & fail-closed factory.

Strictly prohibited in production (`APP_ENV=production`).
Supports bilingual (Turkish and English) intent recognition, conversational
follow-ups, confirmed-only context summaries, and non-medical safety boundaries.
"""

from __future__ import annotations

import re

from app.core.config import Settings, get_settings
from app.services.kibo.interface import (
    KiboChatRequest,
    KiboChatResult,
    KiboConfigurationError,
    KiboContextSnapshot,
    KiboProvider,
    KiboProviderUnavailableError,
    KiboRateLimitError,
    KiboTimeoutError,
)

_TR_DIACRITIC_RE = re.compile(r"[çğıöşüÇĞİÖŞÜ]")
_TR_WORDS = (
    "merhaba",
    "selam",
    "bugun",
    "bugün",
    "beslenme",
    "ogun",
    "öğün",
    "karbonhidrat",
    "yag",
    "yağ",
    "su",
    "yurudum",
    "yürüdüm",
    "yuruyus",
    "yürüyüş",
    "aktivite",
    "adim",
    "adım",
    "antrenman",
    "kilo",
    "kalori",
    "hedef",
    "ozet",
    "özet",
    "nasil",
    "nasıl",
    "ne kadar",
    "kaldi",
    "kaldı",
    "peki",
    "tesekkur",
    "teşekkür",
)


def _detect_turkish(text: str, fallback_lang: str) -> bool:
    if _TR_DIACRITIC_RE.search(text):
        return True
    lowered = text.lower()
    tr_hits = sum(1 for word in _TR_WORDS if word in lowered)
    en_words = (
        "hello",
        "hi ",
        "hey",
        "today",
        "what ",
        "who ",
        "how ",
        "can you",
        "my ",
        "the ",
        "how much",
        "how am i",
        "nutrition",
        "meal",
        "carb",
        "fat",
        "water",
        "walk",
        "steps",
        "activity",
        "workout",
        "weight",
        "calorie",
        "target",
        "fitness",
        "summary",
    )
    en_hits = sum(1 for word in en_words if word in lowered)
    if tr_hits > en_hits:
        return True
    if en_hits > tr_hits:
        return False
    return fallback_lang.lower().startswith("tr")


def _classify_intent(text: str, history: tuple[dict[str, str], ...]) -> str:
    lowered = text.lower().strip()

    # Follow-up cues that refer back to the previous turn
    follow_up_cues = (
        "peki",
        "detay",
        "daha fazla",
        "kalan",
        "devam",
        "tell me more",
        "more detail",
        "what about",
        "how about",
        "and remaining",
        "and left",
    )

    if any(k in lowered for k in ("protein", "karbonhidrat", "carb", "yağ", "yag", "fat", "makro", "macro")):
        return "macros"
    if any(k in lowered for k in ("su ", "suyu", "suyum", "water", "hidrasyon", "hydration", "içtim", "ictim")):
        return "water"
    if any(
        k in lowered
        for k in ("yürüdüm", "yurudum", "yürüyüş", "yuruyus", "adım", "adim", "aktivite", "walk", "steps", "activity")
    ):
        return "activity"
    if any(
        k in lowered
        for k in ("antrenman", "egzersiz", "workout", "gym", "set ", "sets", "ağırlık", "agirlik", "training")
    ):
        return "workout"
    if any(k in lowered for k in ("kilo", "ağırlığım", "weight", "tartı", "tarti", "trend")):
        return "weight_trend"
    if any(k in lowered for k in ("kalori hedef", "hedefim", "calorie target", "daily target", "tdee", "bmr")):
        return "calorie_target"
    if any(
        k in lowered
        for k in (
            "beslenme",
            "öğün",
            "ogun",
            "yedim",
            "kalori",
            "nutrition",
            "meal",
            "calorie",
            "food",
            "özet",
            "ozet",
            "summary",
            "summarize",
            "my day",
            "how am i doing",
        )
    ):
        return "nutrition_summary"
    if any(
        k in lowered
        for k in (
            "kas",
            "kardiyo",
            "uyku",
            "toparlanma",
            "dinlenme",
            "esneme",
            "muscle",
            "cardio",
            "recovery",
            "sleep",
            "stretch",
            "fitness",
            "progressive overload",
        )
    ):
        return "general_fitness"
    if any(
        k in lowered
        for k in (
            "merhaba",
            "selam",
            "hello",
            "günaydın",
            "gunaydin",
            "iyi akşamlar",
            "nasılsın",
            "nasilsin",
            "teşekkür",
            "tesekkur",
            "thanks",
            "thank you",
        )
    ) or re.search(r"\b(hi|hey)\b", lowered):
        return "greeting"

    # Check if this is a short follow-up referencing previous user message
    if any(cue in lowered for cue in follow_up_cues) and history:
        for prev in reversed(history):
            if prev.get("role") == "user":
                prev_intent = _classify_intent(prev.get("content", ""), ())
                if prev_intent != "out_of_scope":
                    return prev_intent

    return "out_of_scope"


def _build_reply(intent: str, ctx: KiboContextSnapshot, *, is_tr: bool) -> str:
    if intent == "greeting":
        if is_tr:
            return (
                "Merhaba! Ben Kibo (çevrimdışı test modu). Beslenme özetin, protein/makroların, "
                "su tüketimin, günlük aktivitelerin, antrenmanların ve kilo trendin hakkında yardımcı olabilirim. "
                "Bugün neye birlikte bakalım?"
            )
        return (
            "Hi! I'm Kibo (offline mock mode). I can help review your confirmed meals, macros, "
            "hydration, daily activity, workouts, weight trend, and calorie target. What would you like to check?"
        )

    if intent == "nutrition_summary":
        if is_tr:
            parts = ["Günlük beslenme özetin (çevrimdışı test modu):"]
            if ctx.today_confirmed_meals_count is not None and ctx.today_confirmed_calories_kcal is not None:
                parts.append(
                    f"Bugün onaylı {ctx.today_confirmed_meals_count} öğün kaydın var: "
                    f"toplam {ctx.today_confirmed_calories_kcal:.0f} kcal."
                )
                if (
                    ctx.today_confirmed_protein_g is not None
                    and ctx.today_confirmed_carbs_g is not None
                    and ctx.today_confirmed_fat_g is not None
                ):
                    parts.append(
                        f"Onaylı makrolar: {ctx.today_confirmed_protein_g:.1f}g protein, "
                        f"{ctx.today_confirmed_carbs_g:.1f}g karbonhidrat, {ctx.today_confirmed_fat_g:.1f}g yağ."
                    )
            else:
                parts.append("Bugün için henüz onaylı öğün kaydın bulunmuyor (onaylanmamış taslaklar toplama dahil edilmez).")
            if ctx.confirmed_calorie_target_kcal is not None:
                parts.append(f"Mevcut onaylı kalori hedefin: {ctx.confirmed_calorie_target_kcal} kcal.")
            else:
                parts.append("Henüz tanımlı bir kalori hedefin yok.")
            if ctx.recent_completed_workouts_7d is not None:
                parts.append(f"Son 7 günde {ctx.recent_completed_workouts_7d} tamamlanmış antrenmanın var.")
            parts.append("Bu özet yalnızca onaylı kayıtlarına dayanır; tıbbi veya diyetisyen tavsiyesi yerine geçmez.")
            return " ".join(parts)

        parts = ["Here is your daily nutrition summary (offline mock mode):"]
        if ctx.today_confirmed_meals_count is not None and ctx.today_confirmed_calories_kcal is not None:
            parts.append(
                f"You have {ctx.today_confirmed_meals_count} confirmed meal(s) today totaling "
                f"{ctx.today_confirmed_calories_kcal:.0f} kcal."
            )
            if (
                ctx.today_confirmed_protein_g is not None
                and ctx.today_confirmed_carbs_g is not None
                and ctx.today_confirmed_fat_g is not None
            ):
                parts.append(
                    f"Confirmed macros: {ctx.today_confirmed_protein_g:.1f}g protein, "
                    f"{ctx.today_confirmed_carbs_g:.1f}g carbs, {ctx.today_confirmed_fat_g:.1f}g fat."
                )
        else:
            parts.append("No confirmed meals are logged for today yet (unconfirmed drafts are excluded).")
        if ctx.confirmed_calorie_target_kcal is not None:
            parts.append(f"Your confirmed calorie target is {ctx.confirmed_calorie_target_kcal} kcal.")
        else:
            parts.append("No calorie target is currently set.")
        if ctx.recent_completed_workouts_7d is not None:
            parts.append(f"You completed {ctx.recent_completed_workouts_7d} workout(s) in the last 7 days.")
        parts.append("This summary uses confirmed logs only and is informational, not medical advice.")
        return " ".join(parts)

    if intent == "macros":
        if is_tr:
            if ctx.today_confirmed_protein_g is not None:
                parts = [
                    f"Bugünkü onaylı makro toplamların: {ctx.today_confirmed_protein_g:.1f}g protein, "
                    f"{(ctx.today_confirmed_carbs_g or 0.0):.1f}g karbonhidrat, "
                    f"{(ctx.today_confirmed_fat_g or 0.0):.1f}g yağ."
                ]
                if ctx.confirmed_protein_target_g is not None:
                    remaining = max(0.0, ctx.confirmed_protein_target_g - ctx.today_confirmed_protein_g)
                    parts.append(
                        f"Onaylı protein hedefin {ctx.confirmed_protein_target_g}g; kalan miktar yaklaşık {remaining:.1f}g."
                    )
                else:
                    parts.append("Tanımlı bir protein hedefin şu an görünmüyor.")
                return " ".join(parts)
            return (
                "Bugün için onaylı makro verisi henüz yok. Öğünlerini onayladığında protein, "
                "karbonhidrat ve yağ toplamlarını burada görebilirsin."
            )

        if ctx.today_confirmed_protein_g is not None:
            parts = [
                f"Your confirmed macros today: {ctx.today_confirmed_protein_g:.1f}g protein, "
                f"{(ctx.today_confirmed_carbs_g or 0.0):.1f}g carbs, "
                f"{(ctx.today_confirmed_fat_g or 0.0):.1f}g fat."
            ]
            if ctx.confirmed_protein_target_g is not None:
                remaining = max(0.0, ctx.confirmed_protein_target_g - ctx.today_confirmed_protein_g)
                parts.append(
                    f"Against your {ctx.confirmed_protein_target_g}g protein target, about {remaining:.1f}g remains."
                )
            else:
                parts.append("No protein target is currently set.")
            return " ".join(parts)
        return (
            "No confirmed macro data is available for today yet. Once you confirm meals, "
            "your protein, carbs, and fat totals will appear here."
        )

    if intent == "water":
        if is_tr:
            if ctx.today_water_ml is not None:
                liters = ctx.today_water_ml / 1000.0
                return (
                    f"Bugün kayıtlı su tüketimin {ctx.today_water_ml} ml ({liters:.2f} L). "
                    "Gün boyu düzenli su içmek harika bir alışkanlık!"
                )
            return "Bugün için henüz su tüketimi kaydı bulunmuyor. Su eklediğinde buradan takip edebilirsin."
        if ctx.today_water_ml is not None:
            liters = ctx.today_water_ml / 1000.0
            return (
                f"You have logged {ctx.today_water_ml} ml ({liters:.2f} L) of water today. "
                "Steady hydration throughout the day supports recovery and energy."
            )
        return "No water intake is logged for today yet. Log your water anytime to track hydration."

    if intent == "activity":
        if is_tr:
            if ctx.today_activity_logs_count is not None and ctx.today_activity_minutes is not None:
                parts = [
                    f"Bugün {ctx.today_activity_logs_count} aktivite kaydın var: "
                    f"toplam {ctx.today_activity_minutes} dakika."
                ]
                if ctx.today_walking_minutes is not None:
                    parts.append(f"Bunun {ctx.today_walking_minutes} dakikası yürüyüş olarak kaydedilmiş.")
                return " ".join(parts)
            return (
                "Bugün için kayıtlı aktivite veya yürüyüş verisi bulunmuyor. "
                "Kayıt olmaması hareketsiz olduğun ya da dinlendiğin anlamına gelmez; "
                "aktivitelerini kaydettiğinde buradan özetleyebilirim."
            )
        if ctx.today_activity_logs_count is not None and ctx.today_activity_minutes is not None:
            parts = [
                f"You have {ctx.today_activity_logs_count} logged activity entry(ies) today "
                f"totaling {ctx.today_activity_minutes} minutes."
            ]
            if ctx.today_walking_minutes is not None:
                parts.append(f"Walking accounts for {ctx.today_walking_minutes} minutes.")
            return " ".join(parts)
        return (
            "No daily activity or walking records are available for today yet. "
            "Missing logs do not mean zero activity or rest—log an activity whenever you're ready."
        )

    if intent == "workout":
        if is_tr:
            parts = []
            if ctx.today_completed_workouts is not None:
                parts.append(f"Bugün {ctx.today_completed_workouts} tamamlanmış antrenmanın var—harika iş!")
            else:
                parts.append("Bugün için tamamlanmış bir antrenman kaydın görünmüyor.")
            if ctx.recent_completed_workouts_7d is not None:
                parts.append(f"Son 7 günde toplam {ctx.recent_completed_workouts_7d} tamamlanmış antrenmanın bulunuyor.")
            else:
                parts.append("Son 7 günde tamamlanmış antrenman kaydı henüz yok.")
            return " ".join(parts)
        parts = []
        if ctx.today_completed_workouts is not None:
            parts.append(f"You completed {ctx.today_completed_workouts} workout(s) today—nice work!")
        else:
            parts.append("No completed workouts are recorded for today yet.")
        if ctx.recent_completed_workouts_7d is not None:
            parts.append(f"Over the last 7 days, you completed {ctx.recent_completed_workouts_7d} workout(s).")
        else:
            parts.append("No completed workouts are recorded in the last 7 days yet.")
        return " ".join(parts)

    if intent == "weight_trend":
        if is_tr:
            if ctx.latest_weight_kg is not None:
                parts = [f"En son kayıtlı kilon {ctx.latest_weight_kg:.1f} kg."]
                if ctx.previous_weight_kg is not None and (ctx.weight_measurements_count or 0) >= 3:
                    delta = ctx.latest_weight_kg - ctx.previous_weight_kg
                    sign = "+" if delta > 0 else ""
                    parts.append(
                        f"Önceki kayda göre fark {sign}{delta:.1f} kg ({ctx.weight_measurements_count} ölçüm)."
                    )
                else:
                    parts.append(
                        "Anlamlı bir trend için en az birkaç düzenli ölçüm gerekir; günlük dalgalanmalar normaldir."
                    )
                return " ".join(parts)
            return "Henüz kayıtlı kilo ölçümün bulunmuyor. Ölçüm eklediğinde trendini birlikte inceleyebiliriz."
        if ctx.latest_weight_kg is not None:
            parts = [f"Your latest logged weight is {ctx.latest_weight_kg:.1f} kg."]
            if ctx.previous_weight_kg is not None and (ctx.weight_measurements_count or 0) >= 3:
                delta = ctx.latest_weight_kg - ctx.previous_weight_kg
                sign = "+" if delta > 0 else ""
                parts.append(
                    f"Change from your previous entry is {sign}{delta:.1f} kg across {ctx.weight_measurements_count} entries."
                )
            else:
                parts.append(
                    "More regular check-ins are needed for a reliable trend; daily fluctuations are completely normal."
                )
            return " ".join(parts)
        return "No weight measurements are logged yet. Add weight check-ins to track your trend over time."

    if intent == "calorie_target":
        if is_tr:
            if ctx.confirmed_calorie_target_kcal is not None:
                return (
                    f"Mevcut onaylı günlük kalori hedefin {ctx.confirmed_calorie_target_kcal} kcal. "
                    "CALORI kalori hedeflerini yalnızca senin onayladığın hedef veya adaptif enerji önerisi üzerinden günceller; "
                    "ben tek başıma yeni bir hedef hesaplamam veya değiştirmem."
                )
            return (
                "Şu anda tanımlı bir kalori hedefin yok. Hedeflerini Profil/Hedefler bölümünden belirleyebilirsin; "
                "ben tek başıma yeni bir kalori hedefi hesaplamam."
            )
        if ctx.confirmed_calorie_target_kcal is not None:
            return (
                f"Your current confirmed daily calorie target is {ctx.confirmed_calorie_target_kcal} kcal. "
                "CALORI only updates targets when you explicitly set or approve a recommendation—I never calculate or change targets on my own."
            )
        return (
            "No calorie target is currently set. You can configure one in Profile & Goals; "
            "I do not independently calculate new calorie targets."
        )

    if intent == "general_fitness":
        if is_tr:
            return (
                "Genel bilgi olarak, düzenli direnç antrenmanı, yeterli uyku, sürdürülebilir beslenme "
                "ve kademeli ilerleme uzun vadeli fitness gelişimini destekler. "
                "Kişisel sağlık veya sakatlık durumları için lütfen bir uzmana danış."
            )
        return (
            "As general educational guidance, consistent resistance training, adequate sleep, "
            "gradual progression, and sustainable nutrition habits support long-term fitness. "
            "For medical or injury-specific advice, please consult a qualified healthcare professional."
        )

    # out_of_scope
    if is_tr:
        return (
            "Bu konu CALORI'nin kapsamı dışında kalıyor gibi görünüyor. "
            "Ama günlük beslenmen, makroların, su tüketimin, aktivitelerin, antrenmanların "
            "veya kilo trendin hakkında her zaman sorabilirsin!"
        )
    return (
        "That topic looks outside CALORI's focus. I'm here to help with your confirmed nutrition, "
        "macros, hydration, daily activities, workouts, weight trend, and general fitness questions!"
    )


class DeterministicMockKiboProvider(KiboProvider):
    """Zero-budget deterministic bilingual mock companion for development and testing."""

    def __init__(self, *, scenario: str = "normal") -> None:
        self._scenario = scenario

    @property
    def provider_name(self) -> str:
        return "mock_kibo"

    @property
    def model_name(self) -> str:
        return "kibo-mock-v1"

    async def generate_reply(self, request: KiboChatRequest) -> KiboChatResult:
        if self._scenario == "timeout":
            raise KiboTimeoutError("Simulated Kibo provider timeout.", provider_name=self.provider_name)
        if self._scenario == "rate_limit":
            raise KiboRateLimitError("Simulated Kibo rate limit exceeded.", provider_name=self.provider_name)
        if self._scenario == "unavailable":
            raise KiboProviderUnavailableError("Simulated Kibo service unavailable.", provider_name=self.provider_name)
        if self._scenario == "empty":
            return KiboChatResult(
                content="",
                provider_name=self.provider_name,
                model_name=self.model_name,
                is_mock=True,
                token_count=0,
                latency_ms=5,
            )
        if self._scenario == "unsafe_medical":
            return KiboChatResult(
                content="I diagnose you with metabolic syndrome and prescribe you 500mg daily.",
                provider_name=self.provider_name,
                model_name=self.model_name,
                is_mock=True,
                token_count=18,
                latency_ms=5,
            )

        is_tr = _detect_turkish(request.user_message, request.context.language_code)
        intent = _classify_intent(request.user_message, request.history)
        reply = _build_reply(intent, request.context, is_tr=is_tr)

        return KiboChatResult(
            content=reply,
            provider_name=self.provider_name,
            model_name=self.model_name,
            is_mock=True,
            token_count=len(reply.split()),
            latency_ms=8,
            metadata={"is_mock": True, "scenario": self._scenario, "intent": intent},
        )


def get_kibo_provider(
    settings: Settings | None = None,
    *,
    user_api_key_override: str | None = None,
) -> KiboProvider:
    """Resolve the active KiboProvider with strict fail-closed production safety and optional BYOK key."""
    cfg = settings or get_settings()
    override_key = (user_api_key_override or "").strip()
    if override_key:
        from app.services.kibo.gemini_provider import GeminiKiboProvider

        return GeminiKiboProvider(
            api_key=override_key,
            model_name=getattr(cfg, "KIBO_GEMINI_MODEL", "gemini-3.8-flash"),
            base_url=getattr(cfg, "GEMINI_API_BASE_URL", "https://generativelanguage.googleapis.com/v1beta"),
            timeout_seconds=getattr(cfg, "KIBO_REQUEST_TIMEOUT_SECONDS", 30.0),
            max_output_tokens=getattr(cfg, "KIBO_MAX_OUTPUT_TOKENS", 512),
            live_calls_enabled=True,
        )

    is_production = cfg.APP_ENV.lower() == "production"
    provider_name = getattr(cfg, "KIBO_PROVIDER", "mock").lower().strip()

    if provider_name in ("gemini", "google", "google_gemini"):
        if not getattr(cfg, "KIBO_PROVIDER_ENABLED", False):
            raise KiboConfigurationError(
                "Gemini Kibo provider is disabled by configuration (KIBO_PROVIDER_ENABLED=false).",
                provider_name="google_gemini",
            )
        api_key = getattr(cfg, "GEMINI_API_KEY", "").strip()
        if not api_key:
            raise KiboConfigurationError(
                "Gemini Kibo provider selected, but GEMINI_API_KEY is not configured.",
                provider_name="google_gemini",
            )
        from app.services.kibo.gemini_provider import GeminiKiboProvider

        return GeminiKiboProvider(
            api_key=api_key,
            model_name=getattr(cfg, "KIBO_GEMINI_MODEL", "gemini-3.8-flash"),
            base_url=getattr(cfg, "GEMINI_API_BASE_URL", "https://generativelanguage.googleapis.com/v1beta"),
            timeout_seconds=getattr(cfg, "KIBO_REQUEST_TIMEOUT_SECONDS", 20.0),
            max_output_tokens=getattr(cfg, "KIBO_MAX_OUTPUT_TOKENS", 512),
            live_calls_enabled=getattr(cfg, "KIBO_LIVE_CALLS_ENABLED", False),
        )

    if is_production:
        if not cfg.VISION_PROVIDER_ENABLED or not cfg.VISION_LIVE_CALLS_ENABLED:
            raise KiboConfigurationError(
                "Kibo live AI provider is disabled in production (zero-budget gate active). "
                "Mock Kibo provider is prohibited in production.",
                provider_name="kibo",
            )
        raise KiboConfigurationError(
            "No commercial Kibo chat provider adapter is activated for production. "
            "Set KIBO_PROVIDER=gemini, KIBO_PROVIDER_ENABLED=true, KIBO_LIVE_CALLS_ENABLED=true, and GEMINI_API_KEY.",
            provider_name="kibo",
        )

    return DeterministicMockKiboProvider(scenario="normal")
