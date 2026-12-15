"""Idempotent production seeders for CALORI Food and Exercise catalogs.

Covers bilingual (EN/TR) Turkish cuisine staples, international whole foods,
explicit preparation states (raw vs cooked/boiled/grilled), and core exercises.
Never connects to live Supabase unless explicitly invoked with a target DB session.
"""

from __future__ import annotations

from dataclasses import dataclass
from decimal import Decimal

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.nutrition import FoodCatalogItem
from app.models.workout import Exercise


@dataclass(frozen=True)
class SeedFoodItem:
    code: str
    name_en: str
    name_tr: str
    category: str
    default_portion_grams: Decimal
    calories_per_100g: Decimal
    protein_per_100g: Decimal
    carbs_per_100g: Decimal
    fat_per_100g: Decimal
    fiber_per_100g: Decimal
    preparation_state: str = "unknown"
    source: str = "USDA FoodData Central (SR Legacy)"
    source_version: str = "2018-04"
    is_verified: bool = True


@dataclass(frozen=True)
class SeedExerciseItem:
    code: str
    name_en: str
    name_tr: str
    primary_muscle_group: str
    secondary_muscle_groups: list[str]
    equipment: str
    category: str
    instructions_en: str
    instructions_tr: str


# Curated bilingual food catalog:
# - Standard single-ingredient foods use USDA FoodData Central (SR Legacy, 2018-04) reference values (is_verified=True).
# - Composite Turkish dishes require TurKomp / dietitian lab verification before production sign-off (is_verified=False).
_USDA_SR = "USDA FoodData Central (SR Legacy)"
_TURKOMP_PENDING = "TurKomp / Culinary Reference Estimate (PROVENANCE REVIEW REQUIRED)"

PRODUCTION_FOOD_CATALOG: tuple[SeedFoodItem, ...] = (
    # Proteins (Cooked / Grilled / Raw explicitly separated)
    SeedFoodItem("tr_chicken_breast_grilled", "Grilled Chicken Breast", "Izgara Tavuk Göğsü", "protein", Decimal("150.00"), Decimal("165.00"), Decimal("31.00"), Decimal("0.00"), Decimal("3.60"), Decimal("0.00"), "grilled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_chicken_breast_raw", "Raw Chicken Breast", "Çiğ Tavuk Göğsü", "protein", Decimal("150.00"), Decimal("120.00"), Decimal("22.50"), Decimal("0.00"), Decimal("2.60"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_chicken_skewer_grilled", "Grilled Chicken Shish", "Tavuk Şiş (Izgara)", "protein", Decimal("180.00"), Decimal("172.00"), Decimal("28.50"), Decimal("1.50"), Decimal("5.40"), Decimal("0.20"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_beef_kofte_grilled", "Grilled Turkish Meatballs (Kofte)", "Izgara Köfte", "protein", Decimal("150.00"), Decimal("245.00"), Decimal("19.50"), Decimal("6.50"), Decimal("15.50"), Decimal("0.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_adana_kebap", "Adana Kebab (Grilled)", "Adana Kebap", "protein", Decimal("180.00"), Decimal("268.00"), Decimal("18.20"), Decimal("2.10"), Decimal("20.80"), Decimal("0.40"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_salmon_grilled", "Grilled Salmon Fillet", "Izgara Somon Fileto", "protein", Decimal("150.00"), Decimal("208.00"), Decimal("20.40"), Decimal("0.00"), Decimal("13.40"), Decimal("0.00"), "grilled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_sea_bass_grilled", "Grilled Sea Bass", "Izgara Levrek", "protein", Decimal("180.00"), Decimal("124.00"), Decimal("23.60"), Decimal("0.00"), Decimal("2.60"), Decimal("0.00"), "grilled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_egg_boiled", "Boiled Egg", "Haşlanmış Yumurta", "protein", Decimal("60.00"), Decimal("155.00"), Decimal("12.60"), Decimal("1.10"), Decimal("10.60"), Decimal("0.00"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_menemen", "Menemen (Turkish Egg & Tomato Dish)", "Menemen", "breakfast", Decimal("220.00"), Decimal("112.00"), Decimal("6.40"), Decimal("4.80"), Decimal("7.50"), Decimal("1.10"), "cooked", _TURKOMP_PENDING, "unverified", False),
    # Soups & Traditional Home Cooking
    SeedFoodItem("tr_red_lentil_soup", "Red Lentil Soup", "Kırmızı Mercimek Çorbası", "soup", Decimal("280.00"), Decimal("62.00"), Decimal("3.60"), Decimal("8.80"), Decimal("1.40"), Decimal("2.10"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_ezogelin_soup", "Ezogelin Soup", "Ezogelin Çorbası", "soup", Decimal("280.00"), Decimal("68.00"), Decimal("3.40"), Decimal("10.20"), Decimal("1.60"), Decimal("2.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tarhana_soup", "Tarhana Soup", "Tarhana Çorbası", "soup", Decimal("250.00"), Decimal("71.00"), Decimal("2.80"), Decimal("10.50"), Decimal("2.00"), Decimal("1.20"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kuru_fasulye_cooked", "Turkish White Bean Stew (Kuru Fasulye)", "Kuru Fasulye Yemeği", "legume", Decimal("220.00"), Decimal("118.00"), Decimal("6.80"), Decimal("14.50"), Decimal("3.50"), Decimal("5.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_nohut_cooked", "Turkish Chickpea Stew", "Nohut Yemeği", "legume", Decimal("220.00"), Decimal("126.00"), Decimal("6.20"), Decimal("15.80"), Decimal("4.10"), Decimal("4.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_manti_yogurt", "Turkish Manti with Yogurt", "Yoğurtlu Mantı", "main_dish", Decimal("250.00"), Decimal("195.00"), Decimal("8.50"), Decimal("24.00"), Decimal("7.20"), Decimal("1.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_karniyarik", "Stuffed Eggplant (Karniyarik)", "Karnıyarık", "main_dish", Decimal("240.00"), Decimal("138.00"), Decimal("6.50"), Decimal("7.20"), Decimal("9.40"), Decimal("2.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    # Grains, Rice, Pasta & Bread
    SeedFoodItem("tr_bulgur_pilaf_cooked", "Cooked Bulgur Pilaf", "Bulgur Pilavı (Pişmiş)", "grain", Decimal("180.00"), Decimal("115.00"), Decimal("3.40"), Decimal("20.50"), Decimal("2.20"), Decimal("3.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_white_rice_pilaf_cooked", "Cooked White Rice Pilaf", "Pirinç Pilavı (Pişmiş)", "grain", Decimal("180.00"), Decimal("148.00"), Decimal("2.70"), Decimal("27.50"), Decimal("3.00"), Decimal("0.50"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_oats_dry", "Rolled Oats (Dry)", "Yulaf Ezmesi (Kuru)", "grain", Decimal("50.00"), Decimal("379.00"), Decimal("13.20"), Decimal("67.70"), Decimal("6.50"), Decimal("10.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_whole_wheat_bread", "Whole Wheat Bread", "Tam Buğday Ekmeği", "grain", Decimal("30.00"), Decimal("247.00"), Decimal("10.50"), Decimal("43.00"), Decimal("3.20"), Decimal("6.80"), "baked", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_simit", "Turkish Sesame Bagel (Simit)", "Susamlı Simit", "breakfast", Decimal("100.00"), Decimal("312.00"), Decimal("10.20"), Decimal("55.40"), Decimal("5.60"), Decimal("3.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pasta_boiled", "Boiled Pasta (Plain)", "Haşlanmış Makarna (Sade)", "grain", Decimal("180.00"), Decimal("131.00"), Decimal("5.00"), Decimal("25.00"), Decimal("1.10"), Decimal("1.80"), "boiled", _USDA_SR, "2018-04", True),
    # Dairy & Breakfast
    SeedFoodItem("tr_white_cheese", "Turkish White Cheese (Beyaz Peynir)", "Beyaz Peynir (Tam Yağlı)", "dairy", Decimal("40.00"), Decimal("264.00"), Decimal("14.20"), Decimal("3.80"), Decimal("21.30"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_lor_cheese", "Curd Cheese (Lor Peyniri)", "Lor Peyniri", "dairy", Decimal("50.00"), Decimal("135.00"), Decimal("15.50"), Decimal("3.20"), Decimal("6.50"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_strained_yogurt", "Strained Yogurt (Suzme Yogurt)", "Süzme Yoğurt", "dairy", Decimal("120.00"), Decimal("115.00"), Decimal("6.80"), Decimal("4.50"), Decimal("7.80"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_plain_yogurt", "Plain Yogurt", "Ev Yoğurdu", "dairy", Decimal("150.00"), Decimal("61.00"), Decimal("3.50"), Decimal("4.70"), Decimal("3.30"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_ayran", "Ayran (Salted Yogurt Drink)", "Ayran", "beverage", Decimal("250.00"), Decimal("37.00"), Decimal("2.00"), Decimal("2.70"), Decimal("2.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_cacik", "Cacik (Yogurt & Cucumber)", "Cacık", "dairy", Decimal("180.00"), Decimal("44.00"), Decimal("2.40"), Decimal("3.60"), Decimal("2.20"), Decimal("0.40"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_black_olives", "Black Olives", "Siyah Zeytin", "fat", Decimal("25.00"), Decimal("185.00"), Decimal("1.60"), Decimal("3.80"), Decimal("18.20"), Decimal("3.20"), "raw", _TURKOMP_PENDING, "unverified", False),
    # Vegetables & Salads
    SeedFoodItem("tr_shepherd_salad", "Turkish Shepherd Salad (Coban Salata)", "Çoban Salatası", "vegetable", Decimal("200.00"), Decimal("54.00"), Decimal("1.10"), Decimal("4.60"), Decimal("3.60"), Decimal("1.50"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_green_salad", "Mixed Green Salad (No Dressing)", "Mevsim Yeşil Salata (Sossuz)", "vegetable", Decimal("150.00"), Decimal("18.00"), Decimal("1.30"), Decimal("3.10"), Decimal("0.20"), Decimal("1.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_broccoli_steamed", "Steamed Broccoli", "Buharda Brokoli", "vegetable", Decimal("150.00"), Decimal("35.00"), Decimal("2.40"), Decimal("7.20"), Decimal("0.40"), Decimal("3.30"), "steamed", _USDA_SR, "2018-04", True),
    # Fruits, Nuts & Oils
    SeedFoodItem("tr_banana_raw", "Banana (Raw)", "Muz", "fruit", Decimal("120.00"), Decimal("89.00"), Decimal("1.10"), Decimal("22.80"), Decimal("0.30"), Decimal("2.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_apple_raw", "Apple (Raw)", "Elma", "fruit", Decimal("150.00"), Decimal("52.00"), Decimal("0.30"), Decimal("13.80"), Decimal("0.20"), Decimal("2.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_almonds_raw", "Raw Almonds", "Çiğ Badem", "fat", Decimal("25.00"), Decimal("579.00"), Decimal("21.20"), Decimal("21.60"), Decimal("49.90"), Decimal("12.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_olive_oil", "Extra Virgin Olive Oil", "Sızma Zeytinyağı", "fat", Decimal("10.00"), Decimal("884.00"), Decimal("0.00"), Decimal("0.00"), Decimal("100.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    # Everyday Turkish Breakfast & Fresh Staples
    SeedFoodItem("tr_toast_cheese", "Grilled Cheese Toast (Tost)", "Kaşarlı Tost", "breakfast", Decimal("150.00"), Decimal("285.00"), Decimal("12.00"), Decimal("30.00"), Decimal("13.00"), Decimal("2.00"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_cucumber_raw", "Cucumber", "Salatalık", "vegetable", Decimal("100.00"), Decimal("15.00"), Decimal("0.70"), Decimal("3.60"), Decimal("0.10"), Decimal("0.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_cherry_tomato", "Cherry Tomato", "Çeri Domates", "vegetable", Decimal("100.00"), Decimal("18.00"), Decimal("0.90"), Decimal("3.90"), Decimal("0.20"), Decimal("1.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_tomato_raw", "Tomato", "Domates", "vegetable", Decimal("120.00"), Decimal("18.00"), Decimal("0.90"), Decimal("3.90"), Decimal("0.20"), Decimal("1.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_parsley_raw", "Fresh Parsley", "Maydanoz", "vegetable", Decimal("15.00"), Decimal("36.00"), Decimal("3.00"), Decimal("6.30"), Decimal("0.80"), Decimal("3.30"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_avocado_raw", "Avocado", "Avokado", "fat", Decimal("80.00"), Decimal("160.00"), Decimal("2.00"), Decimal("8.50"), Decimal("14.70"), Decimal("6.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_green_olives", "Green Olives", "Yeşil Zeytin", "fat", Decimal("25.00"), Decimal("145.00"), Decimal("1.00"), Decimal("3.80"), Decimal("15.30"), Decimal("3.30"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_black_tea", "Black Tea (Unsweetened)", "Siyah Çay (Şekersiz)", "beverage", Decimal("120.00"), Decimal("1.00"), Decimal("0.00"), Decimal("0.30"), Decimal("0.00"), Decimal("0.00"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_kasar_cheese", "Kasar Cheese", "Kaşar Peyniri", "dairy", Decimal("40.00"), Decimal("350.00"), Decimal("25.00"), Decimal("2.00"), Decimal("27.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_omelette", "Plain Omelette", "Omlet", "breakfast", Decimal("140.00"), Decimal("154.00"), Decimal("10.60"), Decimal("0.70"), Decimal("11.70"), Decimal("0.00"), "cooked", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_butter", "Butter", "Tereyağı", "fat", Decimal("10.00"), Decimal("717.00"), Decimal("0.90"), Decimal("0.10"), Decimal("81.10"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_honey", "Honey", "Bal", "breakfast", Decimal("20.00"), Decimal("304.00"), Decimal("0.30"), Decimal("82.40"), Decimal("0.00"), Decimal("0.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_milk_semi", "Semi-Skimmed Milk", "Yarım Yağlı Süt", "dairy", Decimal("200.00"), Decimal("47.00"), Decimal("3.30"), Decimal("4.80"), Decimal("1.50"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
)

PRODUCTION_EXERCISE_CATALOG: tuple[SeedExerciseItem, ...] = (
    SeedExerciseItem("ex_barbell_bench_press", "Barbell Bench Press", "Barbell Bench Press", "chest", ["triceps", "shoulders"], "barbell", "compound_strength", "Lie flat on bench, lower bar to mid-chest with control, press to lockout.", "Benchte sırtüstü uzanın, barı göğüs ortasına kontrollü indirin ve itin."),
    SeedExerciseItem("ex_incline_db_press", "Incline Dumbbell Press", "Incline Dumbbell Press", "chest", ["shoulders", "triceps"], "dumbbell", "compound_strength", "Press dumbbells upward from upper chest on a 30-degree incline bench.", "30 derece eğimli sehpa üzerinde dambılları üst göğüsten yukarı itin."),
    SeedExerciseItem("ex_push_up", "Push-Up", "Şınav", "chest", ["triceps", "core"], "bodyweight", "bodyweight", "Maintain a rigid plank line, lower chest toward floor, press back up.", "Gövdeyi düz plank hizasında tutup göğsü yere yaklaştırın ve geri itin."),
    SeedExerciseItem("ex_barbell_back_squat", "Barbell Back Squat", "Barbell Back Squat", "legs", ["glutes", "core"], "barbell", "compound_strength", "Brace core, sit hips back and down until thighs are parallel, drive up.", "Gövdeyi sabitleyip kalçayı geriye alarak uyluklar yere paralel olana dek çömelin."),
    SeedExerciseItem("ex_romanian_deadlift", "Romanian Deadlift", "Romanian Deadlift", "legs", ["glutes", "back"], "barbell", "compound_strength", "Hinge at hips with soft knees, keep bar close to legs, drive hips forward.", "Dizleri hafif kırıp kalçadan menteşe hareketi yapın, barı bacaklara yakın indirin."),
    SeedExerciseItem("ex_leg_press", "Leg Press", "Leg Press", "legs", ["glutes"], "machine", "compound_strength", "Lower sled under control without lifting lower back off pad, press through midfoot.", "Belinizi sehpadan kaldırmadan ağırlığı indirin ve ayak ortasından itin."),
    SeedExerciseItem("ex_pull_up", "Pull-Up", "Barfiks", "back", ["biceps", "core"], "bodyweight", "bodyweight", "Grip bar slightly wider than shoulders, pull chest toward bar, lower slowly.", "Barı omuz genişliğinden biraz açık tutun, göğsü bara çekip yavaşça inin."),
    SeedExerciseItem("ex_lat_pulldown", "Lat Pulldown", "Lat Pulldown", "back", ["biceps"], "cable", "compound_strength", "Pull bar down to upper chest by driving elbows toward ribs.", "Dirsekleri kaburgalara doğru çekerek barı üst göğse indirin."),
    SeedExerciseItem("ex_barbell_row", "Barbell Bent-Over Row", "Barbell Row", "back", ["biceps", "core"], "barbell", "compound_strength", "Hinge torso forward with neutral spine and row bar toward lower ribcage.", "Omurgayı düz tutup öne eğilin ve barı alt göğüs hizasına çekin."),
    SeedExerciseItem("ex_overhead_press", "Overhead Barbell Press", "Overhead Press", "shoulders", ["triceps", "core"], "barbell", "compound_strength", "Brace glutes and core, press bar vertically overhead without leaning back.", "Karın ve kalçayı sıkın, beli geriye bükmeden barı dikey olarak baş üstüne itin."),
    SeedExerciseItem("ex_db_lateral_raise", "Dumbbell Lateral Raise", "Dumbbell Lateral Raise", "shoulders", [], "dumbbell", "isolation_strength", "Raise dumbbells to shoulder height with slight elbow bend, lower smoothly.", "Dirsekleri hafif bükülü tutup dambılları omuz hizasına kaldırın ve kontrollü indirin."),
    SeedExerciseItem("ex_db_bicep_curl", "Dumbbell Bicep Curl", "Dumbbell Bicep Curl", "biceps", [], "dumbbell", "isolation_strength", "Keep elbows fixed at sides and curl dumbbells smoothly without swinging.", "Dirsekleri gövde yanında sabit tutup sallanmadan dambılları kaldırın."),
    SeedExerciseItem("ex_cable_tricep_pushdown", "Cable Tricep Pushdown", "Cable Tricep Pushdown", "triceps", [], "cable", "isolation_strength", "Keep upper arms pinned to sides and extend forearms until full contraction.", "Üst kolları gövdeye sabitleyip ön kolları tam gerginliğe kadar aşağı itin."),
    SeedExerciseItem("ex_hip_thrust", "Barbell Hip Thrust", "Barbell Hip Thrust", "glutes", ["legs"], "barbell", "compound_strength", "Rest upper back on bench, drive hips upward to full glute lockout.", "Üst sırtı sehpaya yaslayıp kalçayı tam hizaya gelene kadar yukarı itin."),
    SeedExerciseItem("ex_plank", "Forearm Plank", "Plank", "core", ["shoulders"], "bodyweight", "core_stability", "Hold a straight line from head to heels on forearms while bracing core.", "Ön kollar üzerinde baştan topuklara düz bir hat koruyarak karnı sıkılı tutun."),
    SeedExerciseItem("ex_treadmill_run", "Treadmill Running", "Koşu Bandı Koşusu", "cardio", ["legs"], "cardio_machine", "cardio", "Maintain upright posture and steady cadence at target pace.", "Dik duruşu koruyarak hedef tempoda düzenli adımlarla koşun."),
)


async def seed_food_catalog(session: AsyncSession) -> int:
    """Idempotently insert missing verified food catalog items. Returns count of newly inserted rows."""
    existing_codes = set(
        (
            await session.scalars(
                select(FoodCatalogItem.code).where(FoodCatalogItem.code.is_not(None))
            )
        ).all()
    )

    inserted = 0
    for item in PRODUCTION_FOOD_CATALOG:
        if item.code in existing_codes:
            continue
        session.add(
            FoodCatalogItem(
                code=item.code,
                name_en=item.name_en,
                name_tr=item.name_tr,
                category=item.category,
                default_portion_grams=item.default_portion_grams,
                calories_per_100g=item.calories_per_100g,
                protein_per_100g=item.protein_per_100g,
                carbs_per_100g=item.carbs_per_100g,
                fat_per_100g=item.fat_per_100g,
                fiber_per_100g=item.fiber_per_100g,
                is_verified=item.is_verified,
                is_mock_catalog_item=False,
                created_by_user_id=None,
            )
        )
        inserted += 1

    if inserted:
        await session.flush()
    return inserted


async def seed_exercise_catalog(session: AsyncSession) -> int:
    """Idempotently insert missing verified exercise catalog items. Returns count of newly inserted rows."""
    existing_codes = set(
        (
            await session.scalars(
                select(Exercise.code).where(Exercise.code.is_not(None))
            )
        ).all()
    )

    inserted = 0
    for item in PRODUCTION_EXERCISE_CATALOG:
        if item.code in existing_codes:
            continue
        session.add(
            Exercise(
                code=item.code,
                name_en=item.name_en,
                name_tr=item.name_tr,
                primary_muscle_group=item.primary_muscle_group,
                secondary_muscle_groups_json=item.secondary_muscle_groups,
                equipment=item.equipment,
                category=item.category,
                instructions_en=item.instructions_en,
                instructions_tr=item.instructions_tr,
                is_mock_catalog_item=False,
                created_by_user_id=None,
            )
        )
        inserted += 1

    if inserted:
        await session.flush()
    return inserted


async def seed_all_catalogs(session: AsyncSession) -> dict[str, int]:
    """Run both food and exercise seeders idempotently."""
    foods_added = await seed_food_catalog(session)
    exercises_added = await seed_exercise_catalog(session)
    return {
        "foods_inserted": foods_added,
        "exercises_inserted": exercises_added,
    }


async def _run_cli_seed() -> None:
    """Idempotently seed production food and exercise catalogs from container startup."""
    from app.core.database import AsyncSessionLocal, engine

    async with AsyncSessionLocal() as session:
        result = await seed_all_catalogs(session)
        await session.commit()
        print(
            f"[seed_catalog] foods_inserted={result['foods_inserted']} "
            f"exercises_inserted={result['exercises_inserted']}"
        )
    await engine.dispose()


if __name__ == "__main__":
    import asyncio

    asyncio.run(_run_cli_seed())
