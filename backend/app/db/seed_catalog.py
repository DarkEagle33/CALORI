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
    # --------------------------------------------------------------------------
    # KYK Dormitory Dinner & Breakfast Menu Catalog (Kayseri GSB Reference)
    # --------------------------------------------------------------------------
    # KYK Soups (250g standard portion)
    SeedFoodItem("kyk_hidiv_soup", "Hidiv Soup (KYK)", "Hidiv Çorbası", "soup", Decimal("250.00"), Decimal("58.00"), Decimal("2.40"), Decimal("7.80"), Decimal("1.90"), Decimal("1.10"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_suleymaniye_soup", "Suleymaniye Soup (KYK)", "Süleymaniye Çorbası", "soup", Decimal("250.00"), Decimal("66.00"), Decimal("3.10"), Decimal("8.90"), Decimal("2.00"), Decimal("1.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_corn_soup", "Creamy Corn Soup (KYK)", "Mısır Çorbası", "soup", Decimal("250.00"), Decimal("74.00"), Decimal("2.10"), Decimal("11.20"), Decimal("2.40"), Decimal("1.20"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_yayla_soup", "Turkish Yogurt Rice Soup (Yayla)", "Yayla Çorbası", "soup", Decimal("250.00"), Decimal("56.00"), Decimal("2.50"), Decimal("7.20"), Decimal("1.90"), Decimal("0.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_roasted_pepper_soup", "Roasted Red Pepper Soup (KYK)", "Köz Biber Çorbası", "soup", Decimal("250.00"), Decimal("52.00"), Decimal("1.60"), Decimal("6.80"), Decimal("2.10"), Decimal("1.30"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cream_mushroom_soup", "Cream of Mushroom Soup (KYK)", "Kremalı Mantar Çorbası", "soup", Decimal("250.00"), Decimal("78.00"), Decimal("2.20"), Decimal("6.90"), Decimal("4.60"), Decimal("0.70"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_tomato_soup", "Tomato Soup (KYK)", "Domates Çorbası", "soup", Decimal("250.00"), Decimal("48.00"), Decimal("1.40"), Decimal("7.40"), Decimal("1.50"), Decimal("1.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_vermicelli_soup", "Seasoned Vermicelli Soup (KYK)", "Terbiyeli Şehriye Çorbası", "soup", Decimal("250.00"), Decimal("62.00"), Decimal("2.30"), Decimal("9.50"), Decimal("1.70"), Decimal("0.50"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_antep_soup", "Antep Soup (KYK)", "Antep Çorbası", "soup", Decimal("250.00"), Decimal("64.00"), Decimal("3.00"), Decimal("8.80"), Decimal("1.80"), Decimal("1.50"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_broccoli_soup", "Broccoli Soup (KYK)", "Brokoli Çorbası", "soup", Decimal("250.00"), Decimal("50.00"), Decimal("2.10"), Decimal("5.60"), Decimal("2.20"), Decimal("1.50"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_dugun_soup", "Turkish Wedding Soup (Dugun)", "Düğün Çorbası", "soup", Decimal("250.00"), Decimal("76.00"), Decimal("4.20"), Decimal("6.50"), Decimal("3.60"), Decimal("0.30"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cennet_soup", "Cennet Cornmeal Soup (KYK)", "Cennet Çorbası", "soup", Decimal("250.00"), Decimal("60.00"), Decimal("1.90"), Decimal("8.60"), Decimal("2.00"), Decimal("0.80"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_carrot_soup", "Carrot Soup (KYK)", "Havuç Çorbası", "soup", Decimal("250.00"), Decimal("46.00"), Decimal("1.20"), Decimal("6.80"), Decimal("1.60"), Decimal("1.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_vegetable_soup", "Vegetable Soup (KYK)", "Sebze Çorbası", "soup", Decimal("250.00"), Decimal("44.00"), Decimal("1.50"), Decimal("6.40"), Decimal("1.40"), Decimal("1.50"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_mengen_soup", "Mengen Soup (KYK)", "Mengen Çorbası", "soup", Decimal("250.00"), Decimal("68.00"), Decimal("2.80"), Decimal("9.20"), Decimal("2.20"), Decimal("1.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_green_lentil_noodle_soup", "Green Lentil & Noodle Soup (KYK)", "Erişteli Yeşil Mercimek Çorbası", "soup", Decimal("250.00"), Decimal("74.00"), Decimal("4.10"), Decimal("11.00"), Decimal("1.50"), Decimal("2.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_toyga_soup", "Toyga Yogurt Chickpea Soup (KYK)", "Toyga Çorbası", "soup", Decimal("250.00"), Decimal("65.00"), Decimal("3.10"), Decimal("8.90"), Decimal("1.90"), Decimal("1.20"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cesminigar_soup", "Cesmi Nigar Lentil Soup (KYK)", "Çeşmi Nigar Çorbası", "soup", Decimal("250.00"), Decimal("68.00"), Decimal("3.50"), Decimal("9.10"), Decimal("2.00"), Decimal("1.90"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_yogurt_wheat_soup", "Yogurt Cracked Wheat Soup (KYK)", "Yoğurtlu Yarma Çorbası", "soup", Decimal("250.00"), Decimal("64.00"), Decimal("2.90"), Decimal("9.40"), Decimal("1.60"), Decimal("1.30"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_arabasi_soup", "Arabasi Chicken Soup (KYK)", "Arabaşı Çorbası", "soup", Decimal("250.00"), Decimal("82.00"), Decimal("5.40"), Decimal("7.80"), Decimal("3.20"), Decimal("0.50"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_anadolu_soup", "Anadolu Soup (KYK)", "Anadolu Çorbası", "soup", Decimal("250.00"), Decimal("62.00"), Decimal("2.80"), Decimal("8.60"), Decimal("1.80"), Decimal("1.20"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_mahluta_soup", "Mahluta Lentil Rice Soup (KYK)", "Mahluta Çorbası", "soup", Decimal("250.00"), Decimal("68.00"), Decimal("3.60"), Decimal("10.20"), Decimal("1.40"), Decimal("2.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    # KYK Main Dishes
    SeedFoodItem("kyk_boiled_chicken_stew", "Seasoned Boiled Chicken Stew (KYK)", "Terbiyeli Tavuk Haşlama", "main_dish", Decimal("250.00"), Decimal("135.00"), Decimal("14.50"), Decimal("4.80"), Decimal("6.20"), Decimal("0.80"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_spinach_stew", "Turkish Spinach Stew (KYK)", "Ispanak Yemeği", "main_dish", Decimal("200.00"), Decimal("68.00"), Decimal("2.80"), Decimal("6.50"), Decimal("3.40"), Decimal("2.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_ratatouille", "Vegetable Ratatouille (KYK)", "Ratatuy Yemeği", "main_dish", Decimal("200.00"), Decimal("76.00"), Decimal("1.80"), Decimal("8.40"), Decimal("4.00"), Decimal("2.30"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_izmir_kofte", "Izmir Meatballs with Potato (KYK)", "İzmir Köfte", "main_dish", Decimal("250.00"), Decimal("162.00"), Decimal("9.50"), Decimal("12.20"), Decimal("8.40"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_fajita", "Chicken Fajita (KYK)", "Tavuk Fajita", "main_dish", Decimal("250.00"), Decimal("145.00"), Decimal("14.20"), Decimal("6.80"), Decimal("6.60"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_sauteed_mushrooms", "Sauteed Mushrooms (KYK)", "Mantar Sote", "main_dish", Decimal("200.00"), Decimal("84.00"), Decimal("3.20"), Decimal("5.40"), Decimal("5.60"), Decimal("1.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_schnitzel", "Chicken Schnitzel (KYK)", "Tavuk Şinitzel", "main_dish", Decimal("200.00"), Decimal("238.00"), Decimal("16.50"), Decimal("15.00"), Decimal("12.40"), Decimal("0.80"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_stuffed_vegetables", "Stuffed Vegetables (Sebze Dolma)", "Karışık Sebze Dolma", "main_dish", Decimal("200.00"), Decimal("112.00"), Decimal("3.20"), Decimal("15.40"), Decimal("4.20"), Decimal("2.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_ciftlik_kebab", "Ciftlik Beef Vegetable Kebab (KYK)", "Çiftlik Kebap", "main_dish", Decimal("250.00"), Decimal("158.00"), Decimal("11.20"), Decimal("9.60"), Decimal("8.20"), Decimal("1.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_green_beans_stew", "Turkish Green Bean Stew (KYK)", "Taze Fasulye Yemeği", "main_dish", Decimal("200.00"), Decimal("64.00"), Decimal("1.90"), Decimal("6.80"), Decimal("3.20"), Decimal("2.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_tantuni_wrap", "Chicken Tantuni Sandwich (KYK)", "Ekmek Arası Tavuk Tantuni", "main_dish", Decimal("200.00"), Decimal("215.00"), Decimal("14.80"), Decimal("22.50"), Decimal("7.20"), Decimal("1.50"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_vegetable_gratin", "Baked Vegetable Gratin (KYK)", "Sebze Graten", "main_dish", Decimal("200.00"), Decimal("124.00"), Decimal("5.20"), Decimal("9.80"), Decimal("7.20"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_mixed_fried_veg", "Mixed Fried Vegetables with Tomato Sauce", "Domates Soslu Karışık Kızartma", "main_dish", Decimal("200.00"), Decimal("138.00"), Decimal("2.00"), Decimal("10.50"), Decimal("9.80"), Decimal("2.60"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_wings", "Roasted Chicken Wings (KYK)", "Tavuk Kanat", "protein", Decimal("250.00"), Decimal("228.00"), Decimal("19.50"), Decimal("1.20"), Decimal("16.00"), Decimal("0.00"), "roasted", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_leek_stew", "Turkish Leek Stew (KYK)", "Pırasa Yemeği", "main_dish", Decimal("200.00"), Decimal("72.00"), Decimal("1.60"), Decimal("9.50"), Decimal("3.10"), Decimal("2.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_kayseri_yaglama", "Kayseri Yaglama Layered Flatbread & Beef", "Kayseri Yağlama", "main_dish", Decimal("250.00"), Decimal("224.00"), Decimal("10.80"), Decimal("22.00"), Decimal("10.40"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_baked_cauliflower", "Baked Cauliflower (KYK)", "Fırın Karnabahar", "main_dish", Decimal("200.00"), Decimal("96.00"), Decimal("4.40"), Decimal("7.20"), Decimal("5.50"), Decimal("2.10"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_fish_sandwich", "Grilled Fish Sandwich (Balik Ekmek)", "Balık Ekmek", "main_dish", Decimal("200.00"), Decimal("218.00"), Decimal("14.50"), Decimal("24.00"), Decimal("6.80"), Decimal("1.40"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_rosto_kofte_puree", "Roast Meatloaf with Mashed Potato (KYK)", "Rosto Köfte ve Püre", "main_dish", Decimal("200.00"), Decimal("168.00"), Decimal("9.80"), Decimal("13.20"), Decimal("8.40"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pea_stew", "Turkish Green Pea Stew (KYK)", "Bezelye Yemeği", "main_dish", Decimal("200.00"), Decimal("88.00"), Decimal("4.20"), Decimal("11.40"), Decimal("2.80"), Decimal("3.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_roast_chicken_roti", "Roasted Chicken Roti (KYK)", "Piliç Roti", "protein", Decimal("250.00"), Decimal("188.00"), Decimal("21.50"), Decimal("1.50"), Decimal("10.60"), Decimal("0.00"), "roasted", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cokertme_kebab", "Beef Cokertme Kebab (KYK)", "Etli Çökertme Kebap", "main_dish", Decimal("250.00"), Decimal("204.00"), Decimal("11.40"), Decimal("15.80"), Decimal("10.60"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pinto_bean_stew", "Turkish Pinto Bean Stew (Barbunya)", "Barbunya Yemeği", "legume", Decimal("200.00"), Decimal("122.00"), Decimal("6.40"), Decimal("15.20"), Decimal("3.80"), Decimal("5.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cheesy_mushroom_pan", "Cheesy Vegetable Mushroom Pan (KYK)", "Kaşarlı Sebzeli Mantar Tava", "main_dish", Decimal("200.00"), Decimal("132.00"), Decimal("7.40"), Decimal("6.20"), Decimal("8.80"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_sini_kebab", "Tray Meatball Kebab (Sini Kebap)", "Sini Kebap", "main_dish", Decimal("250.00"), Decimal("186.00"), Decimal("11.60"), Decimal("8.20"), Decimal("11.80"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_chop", "Grilled Chicken Thigh Chop (KYK)", "Tavuk Pirzola", "protein", Decimal("250.00"), Decimal("196.00"), Decimal("20.80"), Decimal("0.80"), Decimal("12.20"), Decimal("0.00"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_mucver", "Zucchini Fritters (Mucver)", "Mücver", "main_dish", Decimal("200.00"), Decimal("148.00"), Decimal("5.40"), Decimal("13.20"), Decimal("8.20"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_hamburger", "Beef Hamburger (KYK)", "Hamburger", "main_dish", Decimal("200.00"), Decimal("254.00"), Decimal("13.40"), Decimal("25.80"), Decimal("10.60"), Decimal("1.40"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_crispy_chicken", "Crispy Fried Chicken (KYK)", "Çıtır Tavuk", "protein", Decimal("200.00"), Decimal("248.00"), Decimal("17.20"), Decimal("14.50"), Decimal("13.40"), Decimal("0.60"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_belen_tava", "Belen Beef Vegetable Pan (KYK)", "Belen Tava", "main_dish", Decimal("250.00"), Decimal("168.00"), Decimal("12.40"), Decimal("6.40"), Decimal("10.20"), Decimal("1.30"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chicken_kulbasti", "Grilled Chicken Kulbasti (KYK)", "Tavuk Külbastı", "protein", Decimal("200.00"), Decimal("176.00"), Decimal("22.40"), Decimal("1.50"), Decimal("8.80"), Decimal("0.20"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_beef_tantuni_wrap", "Beef Tantuni Sandwich (KYK)", "Ekmek Arası Et Tantuni", "main_dish", Decimal("250.00"), Decimal("226.00"), Decimal("13.80"), Decimal("22.00"), Decimal("9.20"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_fish_fillet_potato", "Baked Fish Fillet with Potato (KYK)", "Balık Fileto ve Fırın Patates", "main_dish", Decimal("200.00"), Decimal("148.00"), Decimal("14.20"), Decimal("10.80"), Decimal("5.20"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cheesy_kofte", "Cheese Stuffed Meatballs (Kasarli Kofte)", "Kaşarlı Köfte", "protein", Decimal("200.00"), Decimal("256.00"), Decimal("18.40"), Decimal("6.20"), Decimal("17.40"), Decimal("0.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_seasonal_turlu", "Seasonal Vegetable Stew (Turlu)", "Mevsim Türlü", "main_dish", Decimal("200.00"), Decimal("78.00"), Decimal("2.20"), Decimal("9.20"), Decimal("3.60"), Decimal("2.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_kofte_sandwich", "Grilled Meatball Sandwich (KYK)", "Ekmek Arası Izgara Köfte", "main_dish", Decimal("200.00"), Decimal("248.00"), Decimal("13.60"), Decimal("24.80"), Decimal("10.40"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    # KYK Sides, Pasta, Pilaf, Salads & Mezes
    SeedFoodItem("kyk_tomato_pasta", "Tomato Sauce Pasta (KYK)", "Salçalı Makarna", "grain", Decimal("200.00"), Decimal("152.00"), Decimal("5.00"), Decimal("26.50"), Decimal("2.80"), Decimal("1.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_baked_pasta", "Baked Cheese Pasta (Firin Makarna)", "Fırın Makarna", "grain", Decimal("150.00"), Decimal("194.00"), Decimal("8.20"), Decimal("23.50"), Decimal("7.40"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_walnut_noodles", "Turkish Noodles with Walnuts (Cevizli Eriste)", "Cevizli Erişte", "grain", Decimal("200.00"), Decimal("198.00"), Decimal("6.80"), Decimal("27.00"), Decimal("6.90"), Decimal("2.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_spaghetti", "Spaghetti with Sauce (KYK)", "Spagetti", "grain", Decimal("200.00"), Decimal("150.00"), Decimal("5.10"), Decimal("26.80"), Decimal("2.50"), Decimal("1.70"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_tomato_bulgur_pilaf", "Tomato Bulgur Pilaf (KYK)", "Salçalı Bulgur Pilavı", "grain", Decimal("200.00"), Decimal("124.00"), Decimal("3.50"), Decimal("21.40"), Decimal("2.70"), Decimal("3.90"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chickpea_rice_pilaf", "Chickpea Rice Pilaf (KYK)", "Nohutlu Pirinç Pilavı", "grain", Decimal("150.00"), Decimal("156.00"), Decimal("3.80"), Decimal("27.80"), Decimal("3.20"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_french_fries", "French Fries (KYK)", "Patates Kızartması", "grain", Decimal("150.00"), Decimal("274.00"), Decimal("3.40"), Decimal("35.00"), Decimal("13.20"), Decimal("3.20"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_mediterranean_salad", "Aegean / Mediterranean Salad (KYK)", "Ege / Akdeniz Salata", "vegetable", Decimal("120.00"), Decimal("48.00"), Decimal("1.40"), Decimal("4.50"), Decimal("2.80"), Decimal("1.80"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_kisir", "Turkish Bulgur Salad (Kisir)", "Kısır", "grain", Decimal("100.00"), Decimal("168.00"), Decimal("4.20"), Decimal("24.80"), Decimal("5.60"), Decimal("4.10"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_haydari", "Haydari Thick Yogurt Dip (KYK)", "Haydari", "dairy", Decimal("100.00"), Decimal("146.00"), Decimal("6.50"), Decimal("4.40"), Decimal("11.40"), Decimal("0.30"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_carrot_tarator", "Carrot Yogurt Tarator (KYK)", "Havuç Tarator", "vegetable", Decimal("100.00"), Decimal("112.00"), Decimal("3.40"), Decimal("7.60"), Decimal("7.40"), Decimal("1.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_arugula_salad", "Arugula Salad (Roka Salata)", "Roka Salata", "vegetable", Decimal("50.00"), Decimal("42.00"), Decimal("2.20"), Decimal("3.50"), Decimal("2.40"), Decimal("1.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cig_kofte", "Meatless Cig Kofte (KYK)", "Çiğ Köfte", "grain", Decimal("100.00"), Decimal("184.00"), Decimal("5.20"), Decimal("29.40"), Decimal("4.80"), Decimal("4.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_lentil_kofte", "Red Lentil Balls (Mercimek Kofte)", "Mercimek Köfte", "legume", Decimal("100.00"), Decimal("158.00"), Decimal("6.40"), Decimal("22.80"), Decimal("4.40"), Decimal("4.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_ezme", "Spicy Tomato Pepper Dip (Ezme)", "Acılı Ezme", "vegetable", Decimal("100.00"), Decimal("72.00"), Decimal("1.40"), Decimal("7.80"), Decimal("3.90"), Decimal("1.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pickles", "Mixed Pickles (Tursu)", "Turşu", "vegetable", Decimal("80.00"), Decimal("18.00"), Decimal("0.60"), Decimal("3.40"), Decimal("0.20"), Decimal("1.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_quarter_bread", "Quarter Turkish White Bread (Ceyrek Ekmek)", "Çeyrek Ekmek", "grain", Decimal("65.00"), Decimal("265.00"), Decimal("8.80"), Decimal("50.50"), Decimal("2.20"), Decimal("2.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    # KYK Desserts, Fruits & Drinks
    SeedFoodItem("kyk_cold_baklava", "Milk Cold Baklava (Soguk Baklava)", "Soğuk Baklava", "dessert", Decimal("100.00"), Decimal("342.00"), Decimal("6.20"), Decimal("44.00"), Decimal("15.80"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_walnut_baklava", "Walnut Baklava (Cevizli Baklava)", "Cevizli Baklava", "dessert", Decimal("100.00"), Decimal("418.00"), Decimal("6.40"), Decimal("52.00"), Decimal("20.60"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cream_cake", "Cream Layer Cake (Yas Pasta)", "Yaş Pasta", "dessert", Decimal("120.00"), Decimal("296.00"), Decimal("4.60"), Decimal("38.50"), Decimal("13.80"), Decimal("0.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_poppy_revani", "Poppy Seed Semolina Cake (Hashasli Revani)", "Haşhaşlı Revani", "dessert", Decimal("100.00"), Decimal("318.00"), Decimal("5.40"), Decimal("49.00"), Decimal("11.20"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_semolina_halva", "Semolina Halva (Irmik Helvasi)", "İrmik Helvası", "dessert", Decimal("100.00"), Decimal("308.00"), Decimal("4.80"), Decimal("46.50"), Decimal("11.40"), Decimal("1.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_chocolate_pudding", "Chocolate Pudding (Kakaolu Puding)", "Kakaolu Puding", "dessert", Decimal("150.00"), Decimal("136.00"), Decimal("3.40"), Decimal("22.40"), Decimal("3.60"), Decimal("0.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pumpkin_dessert", "Pumpkin Dessert with Tahini & Walnut", "Cevizli Tahinli Bal Kabağı Tatlısı", "dessert", Decimal("150.00"), Decimal("212.00"), Decimal("3.60"), Decimal("34.00"), Decimal("7.40"), Decimal("2.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cyprus_dessert", "Cyprus Coconut Cake (Kibris Tatlisi)", "Kıbrıs Tatlısı", "dessert", Decimal("120.00"), Decimal("286.00"), Decimal("4.80"), Decimal("40.00"), Decimal("11.80"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_tulumba_dessert", "Tulumba Fried Syrup Pastry", "Tulumba Tatlısı", "dessert", Decimal("100.00"), Decimal("348.00"), Decimal("4.20"), Decimal("55.00"), Decimal("12.40"), Decimal("0.80"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_kadayif_pudding", "Kadayif Milk Pudding (Kadayifli Muhallebi)", "Kadayıflı Muhallebi", "dessert", Decimal("150.00"), Decimal("218.00"), Decimal("4.40"), Decimal("31.00"), Decimal("8.40"), Decimal("0.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_tangerine", "Tangerine (Mandalina)", "Mandalina", "fruit", Decimal("175.00"), Decimal("53.00"), Decimal("0.80"), Decimal("13.30"), Decimal("0.30"), Decimal("1.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_orange", "Orange (Portakal)", "Portakal", "fruit", Decimal("175.00"), Decimal("47.00"), Decimal("0.90"), Decimal("11.80"), Decimal("0.10"), Decimal("2.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_fruit_juice", "Fruit Juice (Meyve Suyu)", "Meyve Suyu", "beverage", Decimal("200.00"), Decimal("48.00"), Decimal("0.30"), Decimal("11.60"), Decimal("0.10"), Decimal("0.10"), "raw", _TURKOMP_PENDING, "unverified", False),
    # KYK Breakfast Items
    SeedFoodItem("kyk_cheese_omelette", "Kasar Cheese Omelette (KYK)", "Kaşarlı Omlet", "breakfast", Decimal("85.00"), Decimal("218.00"), Decimal("14.80"), Decimal("1.40"), Decimal("17.00"), Decimal("0.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_sucuk_omelette", "Sucuk Omelette (KYK)", "Sucuklu Omlet", "breakfast", Decimal("85.00"), Decimal("226.00"), Decimal("13.60"), Decimal("1.60"), Decimal("18.40"), Decimal("0.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_white_cheese_omelette", "White Cheese Omelette (KYK)", "Peynirli Omlet", "breakfast", Decimal("90.00"), Decimal("194.00"), Decimal("12.80"), Decimal("1.80"), Decimal("15.00"), Decimal("0.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_fried_sausage", "Fried / Tomato Sauce Sausage (KYK)", "Sosis Kızartma / Salçalı Sosis", "breakfast", Decimal("100.00"), Decimal("268.00"), Decimal("11.40"), Decimal("4.20"), Decimal("22.80"), Decimal("0.20"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_fried_sucuk", "Fried Beef Sucuk (KYK)", "Dana Sucuk Kızartma", "breakfast", Decimal("50.00"), Decimal("332.00"), Decimal("18.50"), Decimal("2.50"), Decimal("27.60"), Decimal("0.00"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_sauteed_potato", "Sauteed Potatoes (Patates Kavurmasi)", "Patates Kavurması", "breakfast", Decimal("150.00"), Decimal("142.00"), Decimal("2.40"), Decimal("18.80"), Decimal("6.40"), Decimal("2.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_potato_salad", "Turkish Potato Salad (KYK)", "Patates Salatası", "breakfast", Decimal("150.00"), Decimal("128.00"), Decimal("2.20"), Decimal("17.60"), Decimal("5.40"), Decimal("2.10"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_potato_croquette", "Potato Croquettes (Patates Kroket)", "Patates Kroket", "breakfast", Decimal("60.00"), Decimal("236.00"), Decimal("4.20"), Decimal("27.40"), Decimal("12.20"), Decimal("2.20"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_boiled_potato", "Boiled Potato (Haslanmis Patates)", "Haşlanmış Patates", "breakfast", Decimal("150.00"), Decimal("87.00"), Decimal("1.90"), Decimal("20.10"), Decimal("0.10"), Decimal("1.80"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_tray_kumpir", "Tray Baked Kumpir Potato (KYK)", "Tepsi Kumpir", "breakfast", Decimal("150.00"), Decimal("178.00"), Decimal("5.40"), Decimal("19.60"), Decimal("8.80"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_tomato_pepper_saute", "Sauteed Tomato & Pepper (KYK)", "Domates Biber Kavurması", "breakfast", Decimal("100.00"), Decimal("74.00"), Decimal("1.40"), Decimal("6.40"), Decimal("4.80"), Decimal("1.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pogaca", "Turkish Savory Pastry (Pogaca)", "Poğaça (Sade / Dereotlu)", "breakfast", Decimal("80.00"), Decimal("336.00"), Decimal("7.40"), Decimal("41.20"), Decimal("15.60"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_acma", "Turkish Soft Bagel (Acma)", "Açma (Zeytinli / Peynirli)", "breakfast", Decimal("90.00"), Decimal("348.00"), Decimal("8.00"), Decimal("44.50"), Decimal("15.20"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cheese_puff_pastry", "Cheese Puff Pastry (Peynirli Milfoy)", "Peynirli Milföy Börek", "breakfast", Decimal("60.00"), Decimal("362.00"), Decimal("8.60"), Decimal("33.50"), Decimal("21.40"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_choco_puff_pastry", "Chocolate Puff Pastry (Cikolatali Milfoy)", "Çikolatalı Milföy Börek", "breakfast", Decimal("60.00"), Decimal("412.00"), Decimal("5.80"), Decimal("44.00"), Decimal("23.60"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_borek", "Cheese / Spinach Borek (KYK)", "Peynirli / Ispanaklı Börek", "breakfast", Decimal("120.00"), Decimal("288.00"), Decimal("8.80"), Decimal("31.40"), Decimal("14.20"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_mixed_pizza", "Mixed Pizza (Karisik Pizza)", "Karışık Pizza", "breakfast", Decimal("150.00"), Decimal("264.00"), Decimal("11.20"), Decimal("31.00"), Decimal("10.40"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_kete_katmer", "Turkish Kete / Katmer Pastry (KYK)", "Kete / Katmer", "breakfast", Decimal("120.00"), Decimal("354.00"), Decimal("7.60"), Decimal("44.80"), Decimal("16.00"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pisi", "Turkish Fried Dough (Pisi)", "Pişi", "breakfast", Decimal("120.00"), Decimal("332.00"), Decimal("7.20"), Decimal("42.00"), Decimal("14.80"), Decimal("1.60"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_pancake", "Pancake (Pankek)", "Pankek", "breakfast", Decimal("60.00"), Decimal("227.00"), Decimal("6.40"), Decimal("28.30"), Decimal("9.70"), Decimal("0.90"), "cooked", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_cake_slice", "Plain / Mosaic Cake Slice (KYK)", "Sade / Mozaik Kek", "breakfast", Decimal("50.00"), Decimal("368.00"), Decimal("5.60"), Decimal("52.00"), Decimal("15.40"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_labne_cheese", "Labne Cream Cheese (KYK)", "Labne Peynir", "dairy", Decimal("20.00"), Decimal("210.00"), Decimal("6.20"), Decimal("4.00"), Decimal("18.80"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_cream_cheese", "Spread Cream Cheese (Krem Peynir)", "Krem Peynir", "dairy", Decimal("20.00"), Decimal("245.00"), Decimal("7.50"), Decimal("4.20"), Decimal("22.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_string_cheese", "Braided / String Cheese (Orgu / Tel Peynir)", "Örgü / Tel Peynir", "dairy", Decimal("40.00"), Decimal("296.00"), Decimal("22.00"), Decimal("2.40"), Decimal("22.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("kyk_jam", "Fruit Jam (Recel)", "Reçel", "breakfast", Decimal("20.00"), Decimal("278.00"), Decimal("0.40"), Decimal("69.00"), Decimal("0.10"), Decimal("0.80"), "cooked", _USDA_SR, "2018-04", True),
    SeedFoodItem("kyk_choco_spread", "Hazelnut Chocolate Spread (KYK)", "Sürülebilir Çikolata", "breakfast", Decimal("20.00"), Decimal("539.00"), Decimal("6.30"), Decimal("57.50"), Decimal("30.90"), Decimal("3.40"), "raw", _TURKOMP_PENDING, "unverified", False),
    # --------------------------------------------------------------------------
    # Extended Turkish Breakfast Pastries, Bakery & Morning Staples
    # --------------------------------------------------------------------------
    SeedFoodItem("tr_pogaca_sade", "Plain Pogaca Pastry", "Sade Poğaça", "breakfast", Decimal("80.00"), Decimal("332.00"), Decimal("7.20"), Decimal("42.00"), Decimal("14.80"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pogaca_peynirli", "Cheese Pogaca Pastry", "Peynirli Poğaça", "breakfast", Decimal("85.00"), Decimal("342.00"), Decimal("9.40"), Decimal("39.50"), Decimal("16.20"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pogaca_patatesli", "Potato Pogaca Pastry", "Patatesli Poğaça", "breakfast", Decimal("90.00"), Decimal("318.00"), Decimal("6.60"), Decimal("43.50"), Decimal("13.20"), Decimal("1.90"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pogaca_zeytinli", "Olive Pogaca Pastry", "Zeytinli Poğaça", "breakfast", Decimal("85.00"), Decimal("346.00"), Decimal("7.00"), Decimal("40.00"), Decimal("17.40"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pogaca_dereotlu", "Dill Pogaca Pastry", "Dereotlu Poğaça", "breakfast", Decimal("80.00"), Decimal("354.00"), Decimal("7.80"), Decimal("36.50"), Decimal("19.40"), Decimal("1.70"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_simit_kasarli", "Cheese Stuffed Simit", "Kaşarlı Simit", "breakfast", Decimal("130.00"), Decimal("328.00"), Decimal("13.40"), Decimal("46.50"), Decimal("9.80"), Decimal("2.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_simit_tereyagli", "Butter Simit", "Tereyağlı Simit", "breakfast", Decimal("110.00"), Decimal("348.00"), Decimal("9.60"), Decimal("51.00"), Decimal("11.40"), Decimal("2.90"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_acma_sade", "Plain Soft Acma Bagel", "Sade Açma", "breakfast", Decimal("90.00"), Decimal("342.00"), Decimal("7.80"), Decimal("45.20"), Decimal("14.60"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_acma_zeytinli", "Olive Acma Bagel", "Zeytinli Açma", "breakfast", Decimal("95.00"), Decimal("356.00"), Decimal("7.60"), Decimal("42.80"), Decimal("17.00"), Decimal("1.90"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_acma_cikolatali", "Chocolate Acma Bagel", "Çikolatalı Açma", "breakfast", Decimal("100.00"), Decimal("386.00"), Decimal("7.40"), Decimal("48.50"), Decimal("17.80"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_milfoy_cikolatali", "Chocolate Puff Pastry (Milfoy)", "Çikolatalı Milföy", "breakfast", Decimal("70.00"), Decimal("416.00"), Decimal("5.90"), Decimal("44.50"), Decimal("23.80"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_su_boregi", "Turkish Water Borek (Su Boregi)", "Su Böreği", "breakfast", Decimal("150.00"), Decimal("268.00"), Decimal("9.60"), Decimal("27.40"), Decimal("13.20"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_sigara_boregi", "Cheese Cigar Borek (Sigara Boregi)", "Sigara Böreği", "breakfast", Decimal("90.00"), Decimal("314.00"), Decimal("9.20"), Decimal("28.00"), Decimal("18.40"), Decimal("1.20"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kol_boregi", "Rolled Borek (Kol Boregi)", "Kol Böreği (Peynirli / Kıymalı)", "breakfast", Decimal("150.00"), Decimal("298.00"), Decimal("9.40"), Decimal("32.00"), Decimal("14.60"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_gozleme_peynirli", "Cheese Gozleme Flatbread", "Peynirli Gözleme", "breakfast", Decimal("180.00"), Decimal("246.00"), Decimal("9.80"), Decimal("31.50"), Decimal("8.80"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_gozleme_patatesli", "Potato Gozleme Flatbread", "Patatesli Gözleme", "breakfast", Decimal("180.00"), Decimal("224.00"), Decimal("5.40"), Decimal("35.00"), Decimal("6.80"), Decimal("2.00"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_croissant", "Butter Croissant", "Kruvasan", "breakfast", Decimal("65.00"), Decimal("406.00"), Decimal("8.20"), Decimal("45.80"), Decimal("21.00"), Decimal("2.60"), "baked", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_waffle", "Belgian Waffle with Chocolate & Fruit", "Waffle", "dessert", Decimal("220.00"), Decimal("312.00"), Decimal("6.20"), Decimal("44.00"), Decimal("12.40"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tost_sucuklu", "Sucuk Cheese Toast", "Sucuklu Tost", "breakfast", Decimal("160.00"), Decimal("304.00"), Decimal("13.20"), Decimal("29.00"), Decimal("14.80"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tost_karisik", "Mixed Toast (Kasar & Sucuk)", "Karışık Tost", "breakfast", Decimal("180.00"), Decimal("312.00"), Decimal("14.00"), Decimal("28.50"), Decimal("15.60"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_fried_egg", "Fried Egg (Sahanda Yumurta)", "Sahanda Yumurta", "breakfast", Decimal("65.00"), Decimal("196.00"), Decimal("13.60"), Decimal("0.80"), Decimal("15.30"), Decimal("0.00"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_cilbir", "Poached Eggs with Yogurt (Cilbir)", "Çılbır", "breakfast", Decimal("220.00"), Decimal("126.00"), Decimal("7.40"), Decimal("3.80"), Decimal("9.00"), Decimal("0.10"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tahin_pekmez", "Tahini & Grape Molasses", "Tahin Pekmez", "breakfast", Decimal("40.00"), Decimal("445.00"), Decimal("9.00"), Decimal("44.00"), Decimal("26.50"), Decimal("4.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kaymak", "Clotted Cream (Kaymak)", "Kaymak", "dairy", Decimal("30.00"), Decimal("586.00"), Decimal("2.20"), Decimal("3.40"), Decimal("62.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_peanut_butter", "Peanut Butter (Unsweetened)", "Fıstık Ezmesi (Şekersiz)", "fat", Decimal("20.00"), Decimal("588.00"), Decimal("25.10"), Decimal("20.00"), Decimal("50.40"), Decimal("6.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_granola", "Oat Granola", "Granola", "breakfast", Decimal("50.00"), Decimal("452.00"), Decimal("10.50"), Decimal("62.00"), Decimal("18.00"), Decimal("7.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_cornflakes", "Corn Flakes Cereal", "Mısır Gevreği", "breakfast", Decimal("40.00"), Decimal("378.00"), Decimal("7.50"), Decimal("84.00"), Decimal("0.90"), Decimal("3.00"), "baked", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_chia_pudding", "Chia Seed Yogurt / Pudding", "Chia Tohumlu Yoğurt / Puding", "breakfast", Decimal("150.00"), Decimal("124.00"), Decimal("5.40"), Decimal("11.20"), Decimal("6.40"), Decimal("4.80"), "raw", _TURKOMP_PENDING, "unverified", False),
    # --------------------------------------------------------------------------
    # Extended Lunch & Dinner Turkish & International Favorites
    # --------------------------------------------------------------------------
    SeedFoodItem("tr_chicken_doner", "Chicken Doner (Portion)", "Tavuk Döner (Porsiyon)", "protein", Decimal("180.00"), Decimal("182.00"), Decimal("22.50"), Decimal("2.40"), Decimal("9.20"), Decimal("0.20"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_beef_doner", "Beef Doner (Portion)", "Et Döner (Porsiyon)", "protein", Decimal("180.00"), Decimal("236.00"), Decimal("21.40"), Decimal("2.00"), Decimal("15.80"), Decimal("0.10"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_doner_durum", "Chicken / Beef Doner Wrap (Durum)", "Döner Dürüm", "main_dish", Decimal("260.00"), Decimal("224.00"), Decimal("14.20"), Decimal("24.80"), Decimal("7.60"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_iskender_kebab", "Iskender Kebab with Yogurt & Butter", "İskender Kebap", "main_dish", Decimal("350.00"), Decimal("228.00"), Decimal("12.60"), Decimal("18.40"), Decimal("11.60"), Decimal("1.00"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_urfa_kebab", "Urfa Kebab (Mild Grilled)", "Urfa Kebap", "protein", Decimal("180.00"), Decimal("262.00"), Decimal("18.40"), Decimal("2.00"), Decimal("20.20"), Decimal("0.30"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_lahmacun", "Turkish Flatbread Pizza (Lahmacun)", "Lahmacun", "main_dish", Decimal("130.00"), Decimal("222.00"), Decimal("9.20"), Decimal("30.50"), Decimal("7.00"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kiymali_pide", "Minced Beef Pide", "Kıymalı Pide", "main_dish", Decimal("250.00"), Decimal("258.00"), Decimal("11.40"), Decimal("33.00"), Decimal("8.80"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kasarli_pide", "Kasar Cheese Pide", "Kaşarlı Pide", "main_dish", Decimal("240.00"), Decimal("286.00"), Decimal("12.60"), Decimal("33.50"), Decimal("11.20"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kusbasili_pide", "Diced Beef Pide", "Kuşbaşılı Pide", "main_dish", Decimal("260.00"), Decimal("248.00"), Decimal("12.80"), Decimal("31.50"), Decimal("7.80"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_et_sote", "Sauteed Beef Cubes (Et Sote)", "Et Sote", "main_dish", Decimal("200.00"), Decimal("168.00"), Decimal("15.40"), Decimal("4.20"), Decimal("9.80"), Decimal("1.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tavuk_sote", "Sauteed Chicken & Vegetables (Tavuk Sote)", "Tavuk Sote", "main_dish", Decimal("220.00"), Decimal("138.00"), Decimal("16.20"), Decimal("5.40"), Decimal("5.60"), Decimal("1.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_imambayildi", "Olive Oil Stuffed Eggplant (Imambayildi)", "İmambayıldı", "main_dish", Decimal("220.00"), Decimal("114.00"), Decimal("1.80"), Decimal("8.60"), Decimal("8.20"), Decimal("2.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_hunkar_begendi", "Beef Stew on Eggplant Puree (Hunkar Begendi)", "Hünkar Beğendi", "main_dish", Decimal("260.00"), Decimal("164.00"), Decimal("10.20"), Decimal("8.60"), Decimal("10.00"), Decimal("1.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tas_kebabi", "Turkish Beef Pot Stew (Tas Kebabi)", "Tas Kebabı", "main_dish", Decimal("240.00"), Decimal("158.00"), Decimal("12.80"), Decimal("7.40"), Decimal("8.60"), Decimal("1.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_orman_kebabi", "Forest Beef & Pea Stew (Orman Kebabi)", "Orman Kebabı", "main_dish", Decimal("240.00"), Decimal("144.00"), Decimal("10.60"), Decimal("9.80"), Decimal("7.00"), Decimal("2.00"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_sulu_kofte", "Meatball Potato Soup Stew (Sulu Kofte)", "Sulu Köfte", "main_dish", Decimal("250.00"), Decimal("112.00"), Decimal("7.20"), Decimal("9.60"), Decimal("4.80"), Decimal("1.20"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_icli_kofte", "Stuffed Bulgur Meatball (Icli Kofte)", "İçli Köfte", "main_dish", Decimal("120.00"), Decimal("248.00"), Decimal("9.80"), Decimal("26.00"), Decimal("11.60"), Decimal("2.80"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_yaprak_sarma", "Stuffed Grape Leaves (Yaprak Sarma)", "Zeytinyağlı Yaprak Sarma", "main_dish", Decimal("150.00"), Decimal("148.00"), Decimal("3.20"), Decimal("22.00"), Decimal("5.20"), Decimal("2.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_biber_dolma", "Stuffed Bell Peppers (Biber Dolma)", "Biber Dolması", "main_dish", Decimal("200.00"), Decimal("126.00"), Decimal("4.40"), Decimal("16.80"), Decimal("4.60"), Decimal("2.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tavuklu_pilav", "Chicken & Rice Pilaf (Tavuklu Pilav)", "Tavuklu Pilav", "main_dish", Decimal("280.00"), Decimal("158.00"), Decimal("11.20"), Decimal("20.40"), Decimal("3.40"), Decimal("0.50"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_tuna_salad", "Tuna Salad (Ton Balikli Salata)", "Ton Balıklı Salata", "main_dish", Decimal("250.00"), Decimal("98.00"), Decimal("11.20"), Decimal("4.20"), Decimal("4.00"), Decimal("1.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_caesar_salad", "Chicken Caesar Salad", "Tavuklu Sezar Salata", "main_dish", Decimal("260.00"), Decimal("146.00"), Decimal("11.60"), Decimal("7.40"), Decimal("7.80"), Decimal("1.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_bolognese_pasta", "Spaghetti Bolognese", "Bolonez Soslu Makarna", "main_dish", Decimal("250.00"), Decimal("164.00"), Decimal("8.80"), Decimal("21.00"), Decimal("4.80"), Decimal("1.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_curry_chicken_pasta", "Curry Chicken Cream Pasta", "Köri Soslu Tavuklu Makarna", "main_dish", Decimal("260.00"), Decimal("188.00"), Decimal("11.40"), Decimal("20.50"), Decimal("6.80"), Decimal("1.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_pesto_pasta", "Pesto Pasta", "Pesto Soslu Makarna", "grain", Decimal("220.00"), Decimal("196.00"), Decimal("6.20"), Decimal("24.80"), Decimal("8.00"), Decimal("1.80"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_mashed_potato", "Mashed Potatoes (Patates Puresi)", "Patates Püresi", "grain", Decimal("180.00"), Decimal("112.00"), Decimal("2.20"), Decimal("16.50"), Decimal("4.20"), Decimal("1.50"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_baked_potato", "Roasted / Baked Potatoes", "Fırın Patates", "grain", Decimal("180.00"), Decimal("118.00"), Decimal("2.40"), Decimal("21.00"), Decimal("2.80"), Decimal("2.20"), "baked", _USDA_SR, "2018-04", True),
    SeedFoodItem("tr_kumru", "Izmir Kumru Sandwich", "Kumru Sandviç", "main_dish", Decimal("240.00"), Decimal("286.00"), Decimal("13.20"), Decimal("28.40"), Decimal("13.20"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_cig_kofte_durum", "Cig Kofte Wrap (Durum)", "Çiğ Köfte Dürüm", "main_dish", Decimal("200.00"), Decimal("198.00"), Decimal("5.80"), Decimal("33.50"), Decimal("4.40"), Decimal("3.80"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_margherita_pizza", "Margherita Pizza", "Margarita Pizza", "main_dish", Decimal("200.00"), Decimal("252.00"), Decimal("10.80"), Decimal("32.40"), Decimal("8.60"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_sutlac", "Baked Rice Pudding (Firin Sutlac)", "Fırın Sütlaç", "dessert", Decimal("200.00"), Decimal("148.00"), Decimal("3.80"), Decimal("25.40"), Decimal("3.40"), Decimal("0.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kazandibi", "Caramelized Milk Pudding (Kazandibi)", "Kazandibi", "dessert", Decimal("160.00"), Decimal("172.00"), Decimal("4.20"), Decimal("29.00"), Decimal("4.20"), Decimal("0.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_kunefe", "Hot Cheese Kunefe Dessert", "Künefe", "dessert", Decimal("150.00"), Decimal("346.00"), Decimal("7.40"), Decimal("42.00"), Decimal("16.40"), Decimal("1.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_trilece", "Tres Leches Caramel Cake (Trilece)", "Trileçe", "dessert", Decimal("150.00"), Decimal("244.00"), Decimal("5.40"), Decimal("36.00"), Decimal("8.60"), Decimal("0.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_profiterol", "Chocolate Profiterole", "Profiterol", "dessert", Decimal("160.00"), Decimal("258.00"), Decimal("4.80"), Decimal("29.50"), Decimal("13.20"), Decimal("1.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("tr_magnolia", "Magnolia Banana/Strawberry Pudding", "Magnolya Tatlısı", "dessert", Decimal("180.00"), Decimal("214.00"), Decimal("4.20"), Decimal("28.40"), Decimal("9.20"), Decimal("0.90"), "raw", _TURKOMP_PENDING, "unverified", False),
    # --------------------------------------------------------------------------
    # Destekler (Sports Nutrition & Dietary Supplements — category="supplement")
    # --------------------------------------------------------------------------
    SeedFoodItem("supp_whey_protein", "Whey Protein Powder (Concentrate)", "Whey Protein Tozu", "supplement", Decimal("30.00"), Decimal("395.00"), Decimal("78.00"), Decimal("8.00"), Decimal("5.50"), Decimal("1.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_whey_isolate", "Whey Protein Isolate Powder", "Whey İzole Protein Tozu", "supplement", Decimal("30.00"), Decimal("372.00"), Decimal("88.00"), Decimal("2.50"), Decimal("1.20"), Decimal("0.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_casein_protein", "Micellar Casein Protein Powder", "Kazein Protein Tozu", "supplement", Decimal("30.00"), Decimal("368.00"), Decimal("78.00"), Decimal("7.00"), Decimal("3.00"), Decimal("1.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_vegan_protein", "Plant / Vegan Protein Powder", "Bitkisel / Vegan Protein Tozu", "supplement", Decimal("30.00"), Decimal("380.00"), Decimal("74.00"), Decimal("9.50"), Decimal("5.00"), Decimal("4.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_mass_gainer", "Mass Gainer Carbohydrate & Protein Powder", "Mass Gainer / Karbonhidrat Tozu", "supplement", Decimal("100.00"), Decimal("388.00"), Decimal("22.00"), Decimal("70.00"), Decimal("2.50"), Decimal("2.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_creatine", "Creatine Monohydrate", "Kreatin Monohidrat", "supplement", Decimal("5.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_bcaa", "BCAA Amino Acid Powder", "BCAA (Dallı Zincirli Amino Asit)", "supplement", Decimal("10.00"), Decimal("200.00"), Decimal("50.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_eaa", "EAA Essential Amino Acids", "EAA (Esansiyel Amino Asit)", "supplement", Decimal("10.00"), Decimal("220.00"), Decimal("55.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_glutamine", "L-Glutamine Powder", "L-Glutamin", "supplement", Decimal("5.00"), Decimal("400.00"), Decimal("100.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_preworkout", "Pre-Workout Formula", "Pre-Workout (Antrenman Öncesi)", "supplement", Decimal("10.00"), Decimal("120.00"), Decimal("15.00"), Decimal("15.00"), Decimal("0.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_lcarnitine", "L-Carnitine Liquid", "L-Karnitin", "supplement", Decimal("15.00"), Decimal("10.00"), Decimal("0.00"), Decimal("2.50"), Decimal("0.00"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_omega3", "Omega-3 Fish Oil Capsule", "Omega-3 Balık Yağı", "supplement", Decimal("2.00"), Decimal("900.00"), Decimal("0.00"), Decimal("0.00"), Decimal("100.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_multivitamin", "Multivitamin / D3 / Magnesium / Zinc", "Multivitamin / D3 / Magnezyum / ZMA", "supplement", Decimal("2.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_protein_bar", "High Protein Bar", "Protein Bar", "supplement", Decimal("50.00"), Decimal("370.00"), Decimal("36.00"), Decimal("34.00"), Decimal("10.00"), Decimal("8.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_protein_milk", "High Protein Milk (Ready to Drink)", "Protein Süt", "supplement", Decimal("500.00"), Decimal("62.00"), Decimal("6.20"), Decimal("5.40"), Decimal("1.60"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_protein_pudding", "High Protein Pudding", "Protein Puding", "supplement", Decimal("200.00"), Decimal("78.00"), Decimal("10.00"), Decimal("6.00"), Decimal("1.50"), Decimal("0.50"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_protein_yogurt", "High Protein Quark / Yogurt", "Protein Yoğurt / Quark", "supplement", Decimal("150.00"), Decimal("74.00"), Decimal("10.50"), Decimal("4.50"), Decimal("1.50"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("supp_cream_of_rice", "Cream of Rice (Pirinç Unu)", "Pirinç Unu (Cream of Rice)", "supplement", Decimal("50.00"), Decimal("366.00"), Decimal("6.50"), Decimal("80.00"), Decimal("1.40"), Decimal("2.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_electrolyte_drink", "Isotonic Electrolyte Sports Drink", "İzotonik / Elektrolit Spor İçeceği", "supplement", Decimal("500.00"), Decimal("24.00"), Decimal("0.00"), Decimal("6.00"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("supp_collagen", "Hydrolyzed Collagen Peptides", "Kolajen Peptit", "supplement", Decimal("10.00"), Decimal("360.00"), Decimal("90.00"), Decimal("0.00"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    # --------------------------------------------------------------------------
    # Extensive Fruits & Dried Fruits (USDA SR Legacy Reference)
    # --------------------------------------------------------------------------
    SeedFoodItem("fr_pear", "Pear (Raw)", "Armut", "fruit", Decimal("160.00"), Decimal("57.00"), Decimal("0.40"), Decimal("15.20"), Decimal("0.10"), Decimal("3.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_strawberry", "Strawberries (Raw)", "Çilek", "fruit", Decimal("150.00"), Decimal("32.00"), Decimal("0.70"), Decimal("7.70"), Decimal("0.30"), Decimal("2.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_watermelon", "Watermelon (Raw)", "Karpuz", "fruit", Decimal("250.00"), Decimal("30.00"), Decimal("0.60"), Decimal("7.60"), Decimal("0.20"), Decimal("0.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_melon", "Honeydew / Cantaloupe Melon", "Kavun", "fruit", Decimal("200.00"), Decimal("34.00"), Decimal("0.80"), Decimal("8.20"), Decimal("0.20"), Decimal("0.90"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_grapes", "Grapes (Green / Red)", "Üzüm (Yeşil / Siyah)", "fruit", Decimal("150.00"), Decimal("69.00"), Decimal("0.70"), Decimal("18.10"), Decimal("0.20"), Decimal("0.90"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_peach", "Peach (Raw)", "Şeftali", "fruit", Decimal("150.00"), Decimal("39.00"), Decimal("0.90"), Decimal("9.50"), Decimal("0.30"), Decimal("1.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_nectarine", "Nectarine (Raw)", "Nektarin", "fruit", Decimal("140.00"), Decimal("44.00"), Decimal("1.10"), Decimal("10.60"), Decimal("0.30"), Decimal("1.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_apricot", "Apricot (Fresh)", "Kayısı (Taze)", "fruit", Decimal("120.00"), Decimal("48.00"), Decimal("1.40"), Decimal("11.10"), Decimal("0.40"), Decimal("2.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_cherry", "Sweet Cherries (Raw)", "Kiraz", "fruit", Decimal("150.00"), Decimal("63.00"), Decimal("1.10"), Decimal("16.00"), Decimal("0.20"), Decimal("2.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_sour_cherry", "Sour Cherries (Raw)", "Vişne", "fruit", Decimal("150.00"), Decimal("50.00"), Decimal("1.00"), Decimal("12.20"), Decimal("0.30"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_plum", "Plum (Green / Red)", "Erik (Yeşil / Kırmızı)", "fruit", Decimal("120.00"), Decimal("46.00"), Decimal("0.70"), Decimal("11.40"), Decimal("0.30"), Decimal("1.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_fig_fresh", "Fresh Fig (Raw)", "Taze İncir", "fruit", Decimal("100.00"), Decimal("74.00"), Decimal("0.80"), Decimal("19.20"), Decimal("0.30"), Decimal("2.90"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_pomegranate", "Pomegranate Seeds", "Nar", "fruit", Decimal("150.00"), Decimal("83.00"), Decimal("1.70"), Decimal("18.70"), Decimal("1.20"), Decimal("4.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_kiwi", "Kiwi (Raw)", "Kivi", "fruit", Decimal("100.00"), Decimal("61.00"), Decimal("1.10"), Decimal("14.70"), Decimal("0.50"), Decimal("3.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_pineapple", "Pineapple (Raw)", "Ananas", "fruit", Decimal("150.00"), Decimal("50.00"), Decimal("0.50"), Decimal("13.10"), Decimal("0.10"), Decimal("1.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_mango", "Mango (Raw)", "Mango", "fruit", Decimal("150.00"), Decimal("60.00"), Decimal("0.80"), Decimal("15.00"), Decimal("0.40"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_blueberry", "Blueberries (Raw)", "Yaban Mersini", "fruit", Decimal("100.00"), Decimal("57.00"), Decimal("0.70"), Decimal("14.50"), Decimal("0.30"), Decimal("2.40"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_raspberry", "Raspberries (Raw)", "Ahududu (Frambuaz)", "fruit", Decimal("100.00"), Decimal("52.00"), Decimal("1.20"), Decimal("11.90"), Decimal("0.70"), Decimal("6.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_blackberry", "Blackberries (Raw)", "Böğürtlen", "fruit", Decimal("100.00"), Decimal("43.00"), Decimal("1.40"), Decimal("9.60"), Decimal("0.50"), Decimal("5.30"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_grapefruit", "Grapefruit (Raw)", "Greyfurt", "fruit", Decimal("200.00"), Decimal("42.00"), Decimal("0.80"), Decimal("10.70"), Decimal("0.10"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_lemon", "Lemon (Raw)", "Limon", "fruit", Decimal("50.00"), Decimal("29.00"), Decimal("1.10"), Decimal("9.30"), Decimal("0.30"), Decimal("2.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_quince", "Quince (Raw)", "Ayva", "fruit", Decimal("180.00"), Decimal("57.00"), Decimal("0.40"), Decimal("15.30"), Decimal("0.10"), Decimal("1.90"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_persimmon", "Persimmon (Trabzon Hurmasi)", "Trabzon Hurması (Cennet Hurması)", "fruit", Decimal("150.00"), Decimal("70.00"), Decimal("0.60"), Decimal("18.60"), Decimal("0.20"), Decimal("3.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_dates_dried", "Medjool / Dried Dates", "Kuru Hurma", "fruit", Decimal("30.00"), Decimal("277.00"), Decimal("1.80"), Decimal("75.00"), Decimal("0.20"), Decimal("6.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_dried_apricot", "Dried Apricots", "Kuru Kayısı", "fruit", Decimal("30.00"), Decimal("241.00"), Decimal("3.40"), Decimal("62.60"), Decimal("0.50"), Decimal("7.30"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_dried_fig", "Dried Figs", "Kuru İncir", "fruit", Decimal("35.00"), Decimal("249.00"), Decimal("3.30"), Decimal("63.90"), Decimal("0.90"), Decimal("9.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_raisins", "Raisins (Dried Grapes)", "Kuru Üzüm", "fruit", Decimal("30.00"), Decimal("299.00"), Decimal("3.10"), Decimal("79.20"), Decimal("0.50"), Decimal("3.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_walnuts", "Walnuts (Raw)", "Ceviz İçi", "fat", Decimal("25.00"), Decimal("654.00"), Decimal("15.20"), Decimal("13.70"), Decimal("65.20"), Decimal("6.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_hazelnuts", "Hazelnuts (Raw)", "Fındık İçi", "fat", Decimal("25.00"), Decimal("628.00"), Decimal("15.00"), Decimal("16.70"), Decimal("60.80"), Decimal("9.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_pistachios", "Pistachios", "Antep Fıstığı", "fat", Decimal("25.00"), Decimal("560.00"), Decimal("20.20"), Decimal("27.20"), Decimal("45.30"), Decimal("10.60"), "roasted", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_peanuts", "Peanuts (Roasted)", "Yer Fıstığı", "fat", Decimal("25.00"), Decimal("585.00"), Decimal("23.70"), Decimal("21.50"), Decimal("49.70"), Decimal("8.00"), "roasted", _USDA_SR, "2018-04", True),
    SeedFoodItem("fr_cashews", "Cashews", "Kaju Fıstığı", "fat", Decimal("25.00"), Decimal("553.00"), Decimal("18.20"), Decimal("30.20"), Decimal("43.80"), Decimal("3.30"), "roasted", _USDA_SR, "2018-04", True),
    # --------------------------------------------------------------------------
    # Extensive Vegetables (USDA SR Legacy Reference)
    # --------------------------------------------------------------------------
    SeedFoodItem("veg_carrot", "Carrot (Raw)", "Havuç", "vegetable", Decimal("100.00"), Decimal("41.00"), Decimal("0.90"), Decimal("9.60"), Decimal("0.20"), Decimal("2.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_zucchini", "Zucchini (Courgette)", "Kabak", "vegetable", Decimal("150.00"), Decimal("17.00"), Decimal("1.20"), Decimal("3.10"), Decimal("0.30"), Decimal("1.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_eggplant", "Eggplant (Aubergine)", "Patlıcan", "vegetable", Decimal("150.00"), Decimal("25.00"), Decimal("1.00"), Decimal("5.90"), Decimal("0.20"), Decimal("3.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_green_pepper", "Green Bell / Sivri Pepper", "Yeşil Biber", "vegetable", Decimal("80.00"), Decimal("20.00"), Decimal("0.90"), Decimal("4.60"), Decimal("0.20"), Decimal("1.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_red_pepper", "Red Bell / Kapya Pepper", "Kırmızı Kapya Biber", "vegetable", Decimal("100.00"), Decimal("31.00"), Decimal("1.00"), Decimal("6.00"), Decimal("0.30"), Decimal("2.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_spinach_raw", "Spinach (Raw)", "Ispanak (Çiğ)", "vegetable", Decimal("100.00"), Decimal("23.00"), Decimal("2.90"), Decimal("3.60"), Decimal("0.40"), Decimal("2.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_cauliflower_boiled", "Cauliflower (Boiled / Steamed)", "Karnabahar (Haşlanmış)", "vegetable", Decimal("150.00"), Decimal("23.00"), Decimal("1.80"), Decimal("4.10"), Decimal("0.50"), Decimal("2.30"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_cabbage_white", "White Cabbage (Raw)", "Beyaz Lahana", "vegetable", Decimal("100.00"), Decimal("25.00"), Decimal("1.30"), Decimal("5.80"), Decimal("0.10"), Decimal("2.50"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_cabbage_red", "Red Cabbage (Raw)", "Mor / Kırmızı Lahana", "vegetable", Decimal("100.00"), Decimal("31.00"), Decimal("1.40"), Decimal("7.40"), Decimal("0.20"), Decimal("2.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_lettuce", "Iceberg / Romaine Lettuce", "Marul / Göbek Aysberg", "vegetable", Decimal("80.00"), Decimal("15.00"), Decimal("1.20"), Decimal("2.90"), Decimal("0.20"), Decimal("1.30"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_arugula", "Arugula (Rocket)", "Roka", "vegetable", Decimal("50.00"), Decimal("25.00"), Decimal("2.60"), Decimal("3.70"), Decimal("0.70"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_dill", "Fresh Dill", "Dereotu", "vegetable", Decimal("15.00"), Decimal("43.00"), Decimal("3.50"), Decimal("7.00"), Decimal("1.10"), Decimal("2.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_mint", "Fresh Mint", "Taze Nane", "vegetable", Decimal("15.00"), Decimal("44.00"), Decimal("3.30"), Decimal("8.40"), Decimal("0.70"), Decimal("6.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_green_onion", "Green Onion (Scallion)", "Taze Soğan", "vegetable", Decimal("30.00"), Decimal("32.00"), Decimal("1.80"), Decimal("7.30"), Decimal("0.20"), Decimal("2.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_onion", "Onion (Raw)", "Kuru Soğan", "vegetable", Decimal("80.00"), Decimal("40.00"), Decimal("1.10"), Decimal("9.30"), Decimal("0.10"), Decimal("1.70"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_garlic", "Garlic (Raw)", "Sarımsak", "vegetable", Decimal("10.00"), Decimal("149.00"), Decimal("6.40"), Decimal("33.10"), Decimal("0.50"), Decimal("2.10"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_mushroom", "White Mushrooms (Raw)", "Kültür Mantarı", "vegetable", Decimal("100.00"), Decimal("22.00"), Decimal("3.10"), Decimal("3.30"), Decimal("0.30"), Decimal("1.00"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_asparagus", "Asparagus (Steamed / Grilled)", "Kuşkonmaz", "vegetable", Decimal("100.00"), Decimal("22.00"), Decimal("2.40"), Decimal("4.10"), Decimal("0.20"), Decimal("2.00"), "steamed", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_brussels_sprouts", "Brussels Sprouts (Boiled)", "Brüksel Lahanası", "vegetable", Decimal("120.00"), Decimal("36.00"), Decimal("2.60"), Decimal("7.10"), Decimal("0.50"), Decimal("2.60"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_celery_root", "Celeriac (Celery Root)", "Kereviz", "vegetable", Decimal("150.00"), Decimal("42.00"), Decimal("1.50"), Decimal("9.20"), Decimal("0.30"), Decimal("1.80"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_beetroot", "Beetroot (Boiled)", "Kırmızı Pancar", "vegetable", Decimal("120.00"), Decimal("44.00"), Decimal("1.70"), Decimal("10.00"), Decimal("0.20"), Decimal("2.00"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_radish", "Red Radish (Raw)", "Kırmızı Turp", "vegetable", Decimal("80.00"), Decimal("16.00"), Decimal("0.70"), Decimal("3.40"), Decimal("0.10"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_okra", "Okra (Cooked)", "Bamya", "vegetable", Decimal("150.00"), Decimal("33.00"), Decimal("1.90"), Decimal("7.50"), Decimal("0.20"), Decimal("3.20"), "cooked", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_artichoke", "Artichoke Heart (Boiled)", "Enginar", "vegetable", Decimal("150.00"), Decimal("53.00"), Decimal("2.90"), Decimal("12.00"), Decimal("0.30"), Decimal("5.70"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_purslane", "Purslane (Semizotu)", "Semizotu", "vegetable", Decimal("100.00"), Decimal("20.00"), Decimal("2.00"), Decimal("3.40"), Decimal("0.40"), Decimal("1.20"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_swiss_chard", "Swiss Chard (Pazi)", "Pazı", "vegetable", Decimal("100.00"), Decimal("19.00"), Decimal("1.80"), Decimal("3.70"), Decimal("0.20"), Decimal("1.60"), "raw", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_green_beans_boiled", "Green Beans (Boiled)", "Haşlanmış Taze Fasulye", "vegetable", Decimal("150.00"), Decimal("35.00"), Decimal("1.90"), Decimal("7.90"), Decimal("0.30"), Decimal("3.20"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_peas_boiled", "Green Peas (Boiled)", "Haşlanmış Bezelye", "vegetable", Decimal("100.00"), Decimal("84.00"), Decimal("5.40"), Decimal("15.60"), Decimal("0.20"), Decimal("5.50"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_sweet_corn", "Sweet Corn (Boiled)", "Haşlanmış Mısır", "vegetable", Decimal("100.00"), Decimal("96.00"), Decimal("3.40"), Decimal("21.00"), Decimal("1.50"), Decimal("2.40"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_sweet_potato", "Sweet Potato (Baked)", "Tatlı Patates (Fırın)", "vegetable", Decimal("180.00"), Decimal("90.00"), Decimal("2.00"), Decimal("20.70"), Decimal("0.20"), Decimal("3.30"), "baked", _USDA_SR, "2018-04", True),
    SeedFoodItem("veg_edamame", "Edamame Soybeans (Boiled)", "Edamame (Soya Fasulyesi)", "vegetable", Decimal("100.00"), Decimal("121.00"), Decimal("11.90"), Decimal("8.90"), Decimal("5.20"), Decimal("5.20"), "boiled", _USDA_SR, "2018-04", True),
    # --------------------------------------------------------------------------
    # Dışarıdan / Restoran (Kayseri Local Favorites & Delivery Chains)
    # --------------------------------------------------------------------------
    # out_doner: Döner & İskender
    SeedFoodItem("out_kral_normal_tavuk_durum", "Kral Donerci Standard Chicken Doner Wrap", "Kral Dönerci Normal Tavuk Döner Dürüm", "out_doner", Decimal("260.00"), Decimal("218.00"), Decimal("13.80"), Decimal("25.00"), Decimal("6.80"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_zurna_tavuk_durum", "Kral Donerci Zurna Chicken Doner Wrap", "Kral Dönerci Zurna Tavuk Döner Dürüm", "out_doner", Decimal("380.00"), Decimal("226.00"), Decimal("12.60"), Decimal("26.40"), Decimal("7.80"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_kasarli_zurna_durum", "Kral Donerci Cheese Zurna Chicken Wrap", "Kral Dönerci Kaşarlı Zurna Tavuk Dürüm", "out_doner", Decimal("400.00"), Decimal("244.00"), Decimal("14.20"), Decimal("25.20"), Decimal("9.60"), Decimal("1.70"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_normal_et_durum", "Kral Donerci Standard Beef Doner Wrap", "Kral Dönerci Normal Et Döner Dürüm", "out_doner", Decimal("250.00"), Decimal("244.00"), Decimal("14.50"), Decimal("23.50"), Decimal("10.20"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_zurna_et_durum", "Kral Donerci Zurna Beef Doner Wrap", "Kral Dönerci Zurna Et Döner Dürüm", "out_doner", Decimal("360.00"), Decimal("250.00"), Decimal("13.80"), Decimal("24.50"), Decimal("10.80"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_tombik_tavuk", "Kral Donerci Tombik Chicken Doner", "Kral Dönerci Tombik Tavuk Döner", "out_doner", Decimal("240.00"), Decimal("224.00"), Decimal("13.60"), Decimal("27.00"), Decimal("6.60"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kral_ekmek_tavuk", "Kral Donerci Bread Chicken Doner", "Kral Dönerci Ekmek Arası Tavuk Döner", "out_doner", Decimal("260.00"), Decimal("222.00"), Decimal("13.40"), Decimal("27.50"), Decimal("6.40"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_donas_tavuk_durum", "Donas Style Chicken Doner Wrap", "Donas Usulü Tavuk Döner Dürüm", "out_doner", Decimal("280.00"), Decimal("218.00"), Decimal("13.80"), Decimal("25.00"), Decimal("6.80"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_donas_et_durum", "Donas Style Beef Doner Wrap", "Donas Usulü Et Döner Dürüm", "out_doner", Decimal("270.00"), Decimal("244.00"), Decimal("14.50"), Decimal("23.50"), Decimal("10.20"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_hatay_zurna_durum", "Hatay Style Zurna Chicken Wrap", "Hatay Usulü Zurna Tavuk Dürüm", "out_doner", Decimal("360.00"), Decimal("226.00"), Decimal("12.40"), Decimal("26.50"), Decimal("7.80"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_tombik_tavuk_doner", "Tombik Bread Chicken Doner", "Tombik Ekmek Tavuk Döner", "out_doner", Decimal("250.00"), Decimal("224.00"), Decimal("13.60"), Decimal("27.00"), Decimal("6.60"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_tombik_et_doner", "Tombik Bread Beef Doner", "Tombik Ekmek Et Döner", "out_doner", Decimal("250.00"), Decimal("248.00"), Decimal("14.20"), Decimal("25.80"), Decimal("9.80"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_soslu_kasarli_doner", "Sauced Cheese Chicken Doner Wrap", "Soslu Kaşarlı Tavuk Döner Dürüm", "out_doner", Decimal("310.00"), Decimal("242.00"), Decimal("14.60"), Decimal("24.80"), Decimal("9.20"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pilav_ustu_et_doner", "Beef Doner over Rice Pilaf", "Pilav Üstü Et Döner", "out_doner", Decimal("340.00"), Decimal("202.00"), Decimal("13.40"), Decimal("17.80"), Decimal("8.60"), Decimal("0.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pilav_ustu_tavuk_doner", "Chicken Doner over Rice Pilaf", "Pilav Üstü Tavuk Döner", "out_doner", Decimal("340.00"), Decimal("178.00"), Decimal("14.20"), Decimal("18.20"), Decimal("5.40"), Decimal("0.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_iskender_restaurant", "Restaurant Iskender Kebab (Full Portion)", "İskender Kebap (Restoran Porsiyon)", "out_doner", Decimal("380.00"), Decimal("236.00"), Decimal("12.80"), Decimal("18.00"), Decimal("12.40"), Decimal("1.00"), "grilled", _TURKOMP_PENDING, "unverified", False),
    # out_pizza: Pizza
    SeedFoodItem("out_pizza_margarita_slice", "Margherita Pizza (1 Large Slice)", "Margarita Pizza (1 Dilim)", "out_pizza", Decimal("110.00"), Decimal("252.00"), Decimal("10.80"), Decimal("32.40"), Decimal("8.60"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pizza_karisik_slice", "Mixed Pizza (1 Large Slice)", "Karışık Pizza (1 Dilim)", "out_pizza", Decimal("120.00"), Decimal("268.00"), Decimal("11.40"), Decimal("30.50"), Decimal("11.00"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pizza_sucuklu_slice", "Sucuk Pizza (1 Large Slice)", "Sucuksever Pizza (1 Dilim)", "out_pizza", Decimal("120.00"), Decimal("284.00"), Decimal("12.00"), Decimal("30.00"), Decimal("12.80"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pizza_bbq_chicken_slice", "BBQ Chicken Pizza (1 Large Slice)", "Tavuklu Barbekü Pizza (1 Dilim)", "out_pizza", Decimal("120.00"), Decimal("262.00"), Decimal("13.20"), Decimal("31.00"), Decimal("9.40"), Decimal("1.70"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pizza_4_cheese_slice", "Four Cheese Pizza (1 Large Slice)", "Dört Peynirli Pizza (1 Dilim)", "out_pizza", Decimal("115.00"), Decimal("292.00"), Decimal("13.40"), Decimal("29.50"), Decimal("13.20"), Decimal("1.50"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pizza_medium_whole", "Medium Mixed Pizza (Whole, 6 Slices)", "Orta Boy Karışık Pizza (Tam)", "out_pizza", Decimal("520.00"), Decimal("266.00"), Decimal("11.20"), Decimal("30.80"), Decimal("10.80"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    # out_burger: Burger & Fast Food
    SeedFoodItem("out_cheeseburger", "Classic Cheeseburger", "Cheeseburger", "out_burger", Decimal("150.00"), Decimal("268.00"), Decimal("13.50"), Decimal("26.00"), Decimal("12.00"), Decimal("1.30"), "grilled", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_big_burger", "Large Flame-Grilled Burger (Whopper Style)", "Büyük Boy Dana Burger (Whopper Tarzı)", "out_burger", Decimal("270.00"), Decimal("248.00"), Decimal("11.20"), Decimal("22.50"), Decimal("12.60"), Decimal("1.40"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_double_burger", "Double Beef Cheeseburger", "Double Cheeseburger", "out_burger", Decimal("240.00"), Decimal("286.00"), Decimal("15.80"), Decimal("21.00"), Decimal("15.40"), Decimal("1.20"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_crispy_chicken_burger", "Crispy Chicken Burger", "Çıtır Tavuk Burger", "out_burger", Decimal("210.00"), Decimal("262.00"), Decimal("12.60"), Decimal("26.50"), Decimal("11.80"), Decimal("1.40"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_chicken_nuggets_6", "Chicken Nuggets (6 Pieces)", "Tavuk Nugget (6'lı)", "out_burger", Decimal("110.00"), Decimal("286.00"), Decimal("15.20"), Decimal("16.50"), Decimal("17.60"), Decimal("0.80"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_chicken_tenders_4", "Crispy Chicken Tenders (4 Pieces)", "Çıtır Tavuk Tenders (4'lü)", "out_burger", Decimal("140.00"), Decimal("264.00"), Decimal("18.40"), Decimal("15.80"), Decimal("14.00"), Decimal("0.80"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_onion_rings_8", "Fried Onion Rings (8 Pieces)", "Soğan Halkası (8'li)", "out_burger", Decimal("100.00"), Decimal("328.00"), Decimal("4.40"), Decimal("36.50"), Decimal("18.20"), Decimal("2.40"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_fries_medium", "Medium Fast-Food French Fries", "Orta Boy Patates Kızartması", "out_burger", Decimal("115.00"), Decimal("312.00"), Decimal("3.40"), Decimal("41.40"), Decimal("14.70"), Decimal("3.80"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_fries_large", "Large Fast-Food French Fries", "Büyük Boy Patates Kızartması", "out_burger", Decimal("155.00"), Decimal("312.00"), Decimal("3.40"), Decimal("41.40"), Decimal("14.70"), Decimal("3.80"), "fried", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_cola_can", "Cola / Regular Soda (330ml)", "Kola / Gazlı İçecek (330ml)", "out_burger", Decimal("330.00"), Decimal("42.00"), Decimal("0.00"), Decimal("10.60"), Decimal("0.00"), Decimal("0.00"), "raw", _USDA_SR, "2018-04", True),
    # out_kayseri: Kayseri Mutfağı, Pide & Kebap
    SeedFoodItem("out_develi_civiklisi", "Develi Civiklisi (Kayseri Chopped Beef Pide)", "Develi Cıvıklısı", "out_kayseri", Decimal("300.00"), Decimal("262.00"), Decimal("13.20"), Decimal("28.50"), Decimal("10.60"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kayseri_mantisi", "Kayseri Manti with Garlic Yogurt & Butter", "Kayseri Mantısı (Restoran Porsiyon)", "out_kayseri", Decimal("280.00"), Decimal("208.00"), Decimal("8.80"), Decimal("24.50"), Decimal("8.40"), Decimal("1.40"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kayseri_yaglama_rest", "Kayseri Yaglama (Sebit Layers with Yogurt)", "Kayseri Yağlaması (Şebit)", "out_kayseri", Decimal("320.00"), Decimal("234.00"), Decimal("11.00"), Decimal("22.50"), Decimal("11.20"), Decimal("1.40"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_pastirmali_pide", "Kayseri Pastirma & Cheese Pide", "Pastırmalı Kaşarlı Pide", "out_kayseri", Decimal("260.00"), Decimal("288.00"), Decimal("15.40"), Decimal("31.00"), Decimal("11.40"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_sucuklu_pide", "Kayseri Sucuk & Cheese Pide", "Kayseri Sucuklu Pide", "out_kayseri", Decimal("260.00"), Decimal("296.00"), Decimal("13.60"), Decimal("30.50"), Decimal("13.40"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kayseri_peynirli_sebzeli_pide", "Kayseri Style Cheese & Vegetable Pide (1 Piece)", "Kayseri Usulü Peynirli & Sebzeli Pide (1 Adet)", "out_kayseri", Decimal("250.00"), Decimal("258.00"), Decimal("10.40"), Decimal("32.40"), Decimal("9.40"), Decimal("2.10"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_kayseri_kiymali_pide", "Kayseri Style Minced Beef Pide (1 Piece)", "Kayseri Usulü Kıymalı Pide (1 Adet)", "out_kayseri", Decimal("260.00"), Decimal("268.00"), Decimal("12.40"), Decimal("30.00"), Decimal("10.60"), Decimal("1.60"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_tepsi_mantisi", "Baked Tray Manti (Kayseri Tepsi Mantisi)", "Kayseri Tepsi Mantısı", "out_kayseri", Decimal("260.00"), Decimal("236.00"), Decimal("9.40"), Decimal("27.80"), Decimal("9.60"), Decimal("1.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_lahmacun_rest", "Stone-Oven Lahmacun (1 Piece)", "Taş Fırın Lahmacun (1 Adet)", "out_kayseri", Decimal("140.00"), Decimal("224.00"), Decimal("9.40"), Decimal("30.00"), Decimal("7.20"), Decimal("1.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_adana_durum", "Adana Kebab Wrap (Durum)", "Adana Kebap Dürüm", "out_kayseri", Decimal("260.00"), Decimal("252.00"), Decimal("13.80"), Decimal("22.00"), Decimal("12.20"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_urfa_durum", "Urfa Kebab Wrap (Durum)", "Urfa Kebap Dürüm", "out_kayseri", Decimal("260.00"), Decimal("248.00"), Decimal("13.80"), Decimal("22.00"), Decimal("11.80"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_ciger_durum", "Grilled Liver Shish Wrap (Ciger Durum)", "Ciğer Şiş Dürüm", "out_kayseri", Decimal("240.00"), Decimal("218.00"), Decimal("16.40"), Decimal("22.50"), Decimal("6.80"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_beyti_sarma", "Beyti Sarma Kebab with Yogurt", "Beyti Sarma Kebap", "out_kayseri", Decimal("340.00"), Decimal("244.00"), Decimal("12.40"), Decimal("19.50"), Decimal("13.00"), Decimal("1.20"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_nevzine_tatlisi", "Kayseri Nevzine Walnut Tahini Dessert", "Kayseri Nevzine Tatlısı", "out_kayseri", Decimal("120.00"), Decimal("386.00"), Decimal("6.40"), Decimal("48.00"), Decimal("18.60"), Decimal("2.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    # out_tantuni: Tantuni & Çiğ Köfte
    SeedFoodItem("out_lavas_tavuk_tantuni", "Lavash Chicken Tantuni Wrap", "Lavaş Tavuk Tantuni", "out_tantuni", Decimal("220.00"), Decimal("206.00"), Decimal("14.60"), Decimal("21.50"), Decimal("6.80"), Decimal("1.60"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_somun_tavuk_tantuni", "Bread Chicken Tantuni", "Somun Ekmek Tavuk Tantuni", "out_tantuni", Decimal("240.00"), Decimal("214.00"), Decimal("14.00"), Decimal("24.80"), Decimal("6.40"), Decimal("1.50"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_lavas_et_tantuni", "Lavash Beef Tantuni Wrap", "Lavaş Et Tantuni", "out_tantuni", Decimal("220.00"), Decimal("232.00"), Decimal("14.80"), Decimal("21.00"), Decimal("9.80"), Decimal("1.50"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_yogurtlu_tantuni", "Yogurt Tantuni Plate", "Yoğurtlu Tantuni", "out_tantuni", Decimal("300.00"), Decimal("188.00"), Decimal("12.20"), Decimal("16.80"), Decimal("8.00"), Decimal("1.20"), "cooked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_cigkofte_durum_normal", "Cig Kofte Wrap (Standard)", "Çiğ Köfte Dürüm (Normal)", "out_tantuni", Decimal("190.00"), Decimal("196.00"), Decimal("5.60"), Decimal("33.00"), Decimal("4.40"), Decimal("3.80"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_cigkofte_durum_mega", "Cig Kofte Wrap (Mega / Double)", "Çiğ Köfte Dürüm (Mega / Double)", "out_tantuni", Decimal("290.00"), Decimal("204.00"), Decimal("5.80"), Decimal("34.50"), Decimal("4.60"), Decimal("4.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_cigkofte_porsiyon", "Cig Kofte Portion (200g)", "Çiğ Köfte Porsiyon (200g)", "out_tantuni", Decimal("200.00"), Decimal("184.00"), Decimal("5.20"), Decimal("29.40"), Decimal("4.80"), Decimal("4.60"), "raw", _TURKOMP_PENDING, "unverified", False),
    # out_sandwich: Tost, Kumru & Sandviç
    SeedFoodItem("out_ayvalik_tost", "Ayvalik Mixed Toast", "Ayvalık Tostu", "out_sandwich", Decimal("260.00"), Decimal("294.00"), Decimal("12.60"), Decimal("28.00"), Decimal("14.60"), Decimal("1.60"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_izmir_kumru", "Izmir Kumru Sandwich", "İzmir Kumru", "out_sandwich", Decimal("250.00"), Decimal("288.00"), Decimal("13.20"), Decimal("28.40"), Decimal("13.40"), Decimal("1.50"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_bazlama_tost", "Bazlama Flatbread Mixed Toast", "Bazlama Karışık Tost", "out_sandwich", Decimal("240.00"), Decimal("298.00"), Decimal("13.40"), Decimal("30.00"), Decimal("13.80"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_patso", "Patso (French Fries & Sausage Sandwich)", "Patso Sandviç", "out_sandwich", Decimal("250.00"), Decimal("276.00"), Decimal("7.40"), Decimal("38.50"), Decimal("10.20"), Decimal("2.40"), "fried", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_tavuklu_wrap", "Grilled Chicken Caesar Wrap", "Tavuklu Sezar Wrap", "out_sandwich", Decimal("260.00"), Decimal("204.00"), Decimal("14.80"), Decimal("20.50"), Decimal("7.00"), Decimal("1.80"), "grilled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_hindi_fume_sandvic", "Smoked Turkey & Cheese Cold Sandwich", "Hindi Füme Soğuk Sandviç", "out_sandwich", Decimal("200.00"), Decimal("216.00"), Decimal("13.20"), Decimal("24.00"), Decimal("7.40"), Decimal("2.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    # out_dessert_cafe: Tatlı & Kahve
    SeedFoodItem("out_fistikli_baklava_3", "Pistachio Baklava (3 Pieces)", "Fıstıklı Baklava (3 Dilim)", "out_dessert_cafe", Decimal("120.00"), Decimal("428.00"), Decimal("7.20"), Decimal("51.00"), Decimal("21.60"), Decimal("2.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_fistikli_katmer", "Gaziantep Pistachio Katmer", "Fıstıklı Katmer Tatlısı", "out_dessert_cafe", Decimal("180.00"), Decimal("392.00"), Decimal("7.80"), Decimal("43.50"), Decimal("20.80"), Decimal("2.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_san_sebastian", "San Sebastian Cheesecake (1 Slice)", "San Sebastian Cheesecake", "out_dessert_cafe", Decimal("160.00"), Decimal("332.00"), Decimal("6.80"), Decimal("24.00"), Decimal("23.20"), Decimal("0.40"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_cikolatali_sufle", "Warm Chocolate Souffle", "Çikolatalı Sufle", "out_dessert_cafe", Decimal("120.00"), Decimal("346.00"), Decimal("6.20"), Decimal("38.00"), Decimal("18.80"), Decimal("2.20"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_ekler_3", "Chocolate Eclairs (3 Pieces)", "Ekler (3 Adet)", "out_dessert_cafe", Decimal("105.00"), Decimal("312.00"), Decimal("5.40"), Decimal("34.00"), Decimal("17.20"), Decimal("1.00"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_brownie", "Chocolate Brownie (1 Piece)", "Çikolatalı Brownie", "out_dessert_cafe", Decimal("90.00"), Decimal("416.00"), Decimal("5.80"), Decimal("50.00"), Decimal("21.40"), Decimal("2.80"), "baked", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_ice_latte", "Iced Caffe Latte (Medium, 350ml)", "Buzlu Latte / Ice Latte (Orta)", "out_dessert_cafe", Decimal("350.00"), Decimal("38.00"), Decimal("2.20"), Decimal("3.80"), Decimal("1.50"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_caramel_macchiato", "Caramel Macchiato (Medium, 350ml)", "Caramel Macchiato (Orta)", "out_dessert_cafe", Decimal("350.00"), Decimal("68.00"), Decimal("2.40"), Decimal("10.20"), Decimal("1.80"), Decimal("0.00"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_mocha", "Caffe Mocha (Medium, 350ml)", "Mocha (Orta)", "out_dessert_cafe", Decimal("350.00"), Decimal("76.00"), Decimal("2.60"), Decimal("11.00"), Decimal("2.40"), Decimal("0.40"), "raw", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_americano", "Americano / Filter Coffee (Unsweetened)", "Americano / Filtre Kahve (Şekersiz)", "out_dessert_cafe", Decimal("300.00"), Decimal("2.00"), Decimal("0.10"), Decimal("0.20"), Decimal("0.00"), Decimal("0.00"), "boiled", _USDA_SR, "2018-04", True),
    SeedFoodItem("out_turkish_coffee", "Turkish Coffee (Plain / Unsweetened)", "Türk Kahvesi (Sade)", "out_dessert_cafe", Decimal("70.00"), Decimal("6.00"), Decimal("0.40"), Decimal("0.80"), Decimal("0.20"), Decimal("0.00"), "boiled", _TURKOMP_PENDING, "unverified", False),
    SeedFoodItem("out_lemonade", "Homemade Lemonade (300ml)", "Ev Yapımı Limonata (300ml)", "out_dessert_cafe", Decimal("300.00"), Decimal("44.00"), Decimal("0.10"), Decimal("11.20"), Decimal("0.00"), Decimal("0.10"), "raw", _TURKOMP_PENDING, "unverified", False),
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
    SeedExerciseItem("ex_cable_front_raise", "Cable Front Raise", "Cable Front Raise (Kablo Ön Omuz)", "shoulders", [], "cable", "isolation_strength", "Hold low-pulley handle with straight arm and raise smoothly to shoulder level.", "Alt kabloyu düz kolla tutup omuz hizasına kontrollü kaldırın ve yavaşça indirin."),
    SeedExerciseItem("ex_db_bicep_curl", "Dumbbell Bicep Curl", "Dumbbell Bicep Curl", "biceps", [], "dumbbell", "isolation_strength", "Keep elbows fixed at sides and curl dumbbells smoothly without swinging.", "Dirsekleri gövde yanında sabit tutup sallanmadan dambılları kaldırın."),
    SeedExerciseItem("ex_cable_tricep_pushdown", "Cable Tricep Pushdown", "Cable Tricep Pushdown", "triceps", [], "cable", "isolation_strength", "Keep upper arms pinned to sides and extend forearms until full contraction.", "Üst kolları gövdeye sabitleyip ön kolları tam gerginliğe kadar aşağı itin."),
    SeedExerciseItem("ex_hip_thrust", "Barbell Hip Thrust", "Barbell Hip Thrust", "glutes", ["legs"], "barbell", "compound_strength", "Rest upper back on bench, drive hips upward to full glute lockout.", "Üst sırtı sehpaya yaslayıp kalçayı tam hizaya gelene kadar yukarı itin."),
    SeedExerciseItem("ex_plank", "Forearm Plank", "Plank", "core", ["shoulders"], "bodyweight", "core_stability", "Hold a straight line from head to heels on forearms while bracing core.", "Ön kollar üzerinde baştan topuklara düz bir hat koruyarak karnı sıkılı tutun."),
    SeedExerciseItem("ex_treadmill_run", "Treadmill Running", "Koşu Bandı Koşusu", "cardio", ["legs"], "cardio_machine", "cardio", "Maintain upright posture and steady cadence at target pace.", "Dik duruşu koruyarak hedef tempoda düzenli adımlarla koşun."),
    # Expanded & Diversified Strength Catalog (Chest, Back, Shoulders, Arms, Legs, Glutes, Core)
    SeedExerciseItem("ex_db_bench_press", "Dumbbell Bench Press", "Dambıl Bench Press", "chest", ["triceps", "shoulders"], "dumbbell", "compound_strength", "Lie flat on bench, lower dumbbells beside chest with elbows at 45 degrees, press to top.", "Düz sehpada dirsekler 45 derecede olacak şekilde dambılları göğüs yanına indirip yukarı itin."),
    SeedExerciseItem("ex_cable_chest_fly", "Cable Chest Fly", "Kablo Göğüs Açış (Cable Fly)", "chest", ["shoulders"], "cable", "isolation_strength", "Keep a slight elbow bend and sweep cable handles together in front of mid-chest.", "Dirsekleri hafif bükülü tutup kabloları göğüs ortasında birbirine yaklaştırarak sıkın."),
    SeedExerciseItem("ex_chest_dips", "Parallel Bar Dips", "Paralel Bar Dips", "chest", ["triceps", "shoulders"], "bodyweight", "compound_strength", "Lean slightly forward, lower until shoulders are below elbows, press back up.", "Gövdeyi hafif öne eğerek kontrollü inin ve göğüs/triceps gücüyle yukarı itin."),
    SeedExerciseItem("ex_pec_deck_fly", "Pec Deck Machine Fly", "Pec Deck (Kelebek) Makine", "chest", ["shoulders"], "machine", "isolation_strength", "Keep chest tall against pad and bring arms together smoothly without shrugging.", "Göğsü dik tutup kolları omuzları kaldırmadan önde birleştirin."),
    SeedExerciseItem("ex_seated_cable_row", "Seated Cable Row", "Oturarak Kablo Çekiş (Seated Row)", "back", ["biceps"], "cable", "compound_strength", "Sit upright, pull handle to lower ribs while squeezing shoulder blades together.", "Dik oturup kürek kemiklerini sıkıştırarak tutamağı alt kaburgalara çekin."),
    SeedExerciseItem("ex_one_arm_db_row", "One-Arm Dumbbell Row", "Tek Kol Dambıl Row", "back", ["biceps", "core"], "dumbbell", "compound_strength", "Brace one hand on bench, row dumbbell toward hip keeping back flat.", "Bir elinizi sehpaya sabitleyip sırtı düz tutarak dambılı kalça hizasına çekin."),
    SeedExerciseItem("ex_face_pull", "Cable Face Pull", "Kablo Face Pull (Arka Omuz & Sırt)", "back", ["shoulders"], "cable", "isolation_strength", "Pull rope toward forehead while externally rotating hands and squeezing rear delts.", "Halatı alnınıza doğru çekerken elleri dışa açıp arka omuz ve üst sırtı sıkın."),
    SeedExerciseItem("ex_deadlift", "Conventional Barbell Deadlift", "Klasik Halter Deadlift", "back", ["legs", "glutes", "core"], "barbell", "compound_strength", "Hinge hips with neutral spine, push floor away with legs, lock out hips at top.", "Omurgayı düz tutup bacaklarla yeri iterek halteri kalça kilidine kadar kaldırın."),
    SeedExerciseItem("ex_db_shoulder_press", "Seated Dumbbell Shoulder Press", "Oturarak Dambıl Omuz Pres", "shoulders", ["triceps"], "dumbbell", "compound_strength", "Press dumbbells smoothly overhead from ear level without arching lower back.", "Beli bükmeden dambılları kulak hizasından baş üstüne kontrollü itin."),
    SeedExerciseItem("ex_rear_delt_fly", "Reverse Dumbbell / Machine Fly", "Arka Omuz Açış (Rear Delt Fly)", "shoulders", ["back"], "dumbbell", "isolation_strength", "Hinge torso forward and sweep arms wide to target posterior deltoids.", "Öne eğilip kolları yanlara açarak arka omuz kaslarını hedefleyin."),
    SeedExerciseItem("ex_arnold_press", "Arnold Dumbbell Press", "Arnold Press", "shoulders", ["triceps"], "dumbbell", "compound_strength", "Rotate palms outward as you press dumbbells from front of shoulders overhead.", "Avuç içlerini dışa döndürerek dambılları omuz önünden baş üstüne itin."),
    SeedExerciseItem("ex_ez_bar_curl", "EZ-Bar Bicep Curl", "Z-Bar Biceps Curl", "biceps", [], "barbell", "isolation_strength", "Keep elbows tucked at sides and curl EZ-bar smoothly to shoulder height.", "Dirsekleri gövde yanında sabit tutup Z-barı omuz hizasına kontrollü kaldırın."),
    SeedExerciseItem("ex_hammer_curl", "Dumbbell Hammer Curl", "Dambıl Hammer Curl (Çekiç)", "biceps", [], "dumbbell", "isolation_strength", "Curl dumbbells with neutral palms facing inward to train biceps and brachialis.", "Avuç içleri birbirine bakacak şekilde nötr tutuşla dambılları kaldırın."),
    SeedExerciseItem("ex_preacher_curl", "Preacher Curl", "Preacher Curl (Sehpada Biceps)", "biceps", [], "barbell", "isolation_strength", "Rest upper arms flat on preacher pad, curl weight up and lower slowly.", "Üst kolları sehpaya tam yaslayıp kontrollü kaldırın ve yavaşça indirin."),
    SeedExerciseItem("ex_skull_crusher", "EZ-Bar Skull Crusher", "Alna Triceps (Skull Crusher)", "triceps", [], "barbell", "isolation_strength", "Keep elbows narrow and stationary, lower EZ-bar behind forehead and extend up.", "Dirsekleri dar ve sabit tutup Z-barı alnın hemen arkasına indirin ve yukarı kilitleyin."),
    SeedExerciseItem("ex_overhead_tricep_ext", "Overhead Dumbbell Tricep Extension", "Baş Üstü Dambıl Triceps Uzatma", "triceps", [], "dumbbell", "isolation_strength", "Lower dumbbell behind head with elbows pointing up, extend fully to top.", "Dirsekler yukarı bakacak şekilde dambılı baş arkasına indirip tam yukarı açın."),
    SeedExerciseItem("ex_close_grip_bench", "Close-Grip Barbell Bench Press", "Dar Tutuş Bench Press", "triceps", ["chest", "shoulders"], "barbell", "compound_strength", "Grip bar shoulder-width, keep elbows tucked close to ribs, press smoothly.", "Barı omuz genişliğinde tutup dirsekleri gövdeye yakın indirerek itin."),
    SeedExerciseItem("ex_bulgarian_split_squat", "Bulgarian Split Squat", "Bulgarian Split Squat", "legs", ["glutes", "core"], "dumbbell", "compound_strength", "Rear foot elevated on bench, lower front knee smoothly and drive through heel.", "Arka ayağı sehpaya yerleştirip ön dizle kontrollü inin ve topuktan kalkın."),
    SeedExerciseItem("ex_leg_extension", "Seated Leg Extension", "Leg Extension (Ön Bacak Makine)", "legs", [], "machine", "isolation_strength", "Extend knees smoothly until quads are fully contracted, lower with control.", "Ön bacak kaslarını üst noktada 1 saniye sıkarak dizleri açın ve kontrollü inin."),
    SeedExerciseItem("ex_lying_leg_curl", "Lying Leg Curl", "Lying Leg Curl (Arka Bacak Makine)", "legs", [], "machine", "isolation_strength", "Keep hips pressed into pad and curl roller toward glutes smoothly.", "Kalçayı sehpadan kaldırmadan silindiri arka bacakla kendinize doğru çekin."),
    SeedExerciseItem("ex_standing_calf_raise", "Standing Calf Raise", "Ayakta Baldır Kaldırma (Calf Raise)", "legs", [], "machine", "isolation_strength", "Lower heels for a full stretch, press high onto balls of feet and pause.", "Topukları tam esnemeye indirip parmak ucunda yükselerek 1 saniye sıkın."),
    SeedExerciseItem("ex_walking_lunge", "Dumbbell Walking Lunge", "Dambıl Walking Lunge (İleri Adım)", "legs", ["glutes", "core"], "dumbbell", "compound_strength", "Step forward with upright torso, lower back knee near floor, drive forward.", "Dik duruşla ileri adım atın, arka dizi yere yaklaştırıp öndeki bacakla yükselin."),
    SeedExerciseItem("ex_hanging_leg_raise", "Hanging Leg Raise", "Barfiks Barında Bacak Kaldırma", "core", [], "bodyweight", "core_stability", "Hang steadily without swinging and curl pelvis/legs upward with abs.", "Sallanmadan asılıp karın kaslarıyla kalça ve bacakları yukarı doğru kıvırın."),
    SeedExerciseItem("ex_cable_crunch", "Kneeling Cable Crunch", "Diz Üstü Kablo Mekik (Cable Crunch)", "core", [], "cable", "core_stability", "Hold rope by temples, round upper spine downward while contracting abs.", "Halatı baş yanında tutup karın kaslarını sıkarak üst gövdeyi aşağı bükün."),
    SeedExerciseItem("ex_kettlebell_swing", "Kettlebell Swing", "Kettlebell Swing", "full_body", ["glutes", "legs", "back", "core"], "kettlebell", "compound_strength", "Hinge at hips and snap glutes explosively to swing kettlebell to chest height.", "Kalçadan menteşe yapıp kalçayı patlayıcı şekilde kilitleyerek kettlebelli göğüs hizasına savurun."),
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
