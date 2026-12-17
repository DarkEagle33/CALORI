import 'dart:convert';

import 'package:http/http.dart' as http;

import 'nutrition_models.dart';

/// Looks up packaged food nutrition by EAN/UPC barcode via the free
/// Open Food Facts API (`world.openfoodfacts.org`), with a small local
/// fallback catalog for popular Turkish packaged staples.
class BarcodeLookupService {
  BarcodeLookupService({http.Client? httpClient})
      : _httpClient = httpClient ?? http.Client();

  final http.Client _httpClient;

  static const Map<String, Food> _offlinePopularBarcodes = {
    '8690504012345': Food(
      id: 'barcode_8690504012345',
      nameEn: 'Sutas Semi-Skimmed Milk',
      nameTr: 'Sütaş Yarım Yağlı Süt',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 46,
        proteinGrams: 3.1,
        carbsGrams: 4.7,
        fatGrams: 1.5,
      ),
      defaultServing: FoodServing(labelEn: '1 glass', labelTr: '1 bardak', grams: 200),
    ),
    '8690526012345': Food(
      id: 'barcode_8690526012345',
      nameEn: 'Pinar Protein Milk (Cacao)',
      nameTr: 'Pınar Protein Kakaolu Süt',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 62,
        proteinGrams: 5.2,
        carbsGrams: 7.4,
        fatGrams: 1.2,
      ),
      defaultServing: FoodServing(labelEn: '1 bottle', labelTr: '1 şişe', grams: 500),
    ),
    '8690637851234': Food(
      id: 'barcode_8690637851234',
      nameEn: 'Eti Lifalif Rolled Oats',
      nameTr: 'Eti Lifalif Yulaf Ezmesi',
      nutritionPer100g: MacronutrientValues(
        caloriesKcal: 356,
        proteinGrams: 12.6,
        carbsGrams: 60.7,
        fatGrams: 7.0,
      ),
      defaultServing: FoodServing(labelEn: '1 bowl', labelTr: '1 kase', grams: 50),
    ),
  };

  static List<({String barcode, String labelTr, String labelEn})>
      get quickSampleBarcodes => const [
            (
              barcode: '8690526012345',
              labelTr: 'Pınar Protein Süt',
              labelEn: 'Protein Milk',
            ),
            (
              barcode: '8690637851234',
              labelTr: 'Eti Lifalif Yulaf',
              labelEn: 'Rolled Oats',
            ),
            (
              barcode: '8690504012345',
              labelTr: 'Sütaş Süt',
              labelEn: 'Semi-Skimmed Milk',
            ),
          ];

  /// Fetches nutrition data per 100g for [rawBarcode]. Returns `null` if not found.
  Future<Food?> lookupBarcode(String rawBarcode) async {
    final cleaned = rawBarcode.replaceAll(RegExp(r'[^0-9]'), '');
    if (cleaned.length < 8) return null;

    if (_offlinePopularBarcodes.containsKey(cleaned)) {
      return _offlinePopularBarcodes[cleaned];
    }

    try {
      final uri = Uri.parse(
        'https://world.openfoodfacts.org/api/v2/product/$cleaned.json'
        '?fields=product_name,product_name_tr,brands,nutriments,serving_quantity',
      );
      final resp = await _httpClient.get(
        uri,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'CALORI-App/1.0 (https://github.com/DarkEagle33/CALORI)',
        },
      ).timeout(const Duration(seconds: 10));

      if (resp.statusCode != 200) return null;

      final decoded = jsonDecode(resp.body);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['status'] != 1) return null;

      final product = decoded['product'];
      if (product is! Map<String, dynamic>) return null;

      final nutriments = product['nutriments'];
      if (nutriments is! Map<String, dynamic>) return null;

      final rawNameTr = (product['product_name_tr'] as String? ?? '').trim();
      final rawName = (product['product_name'] as String? ?? '').trim();
      final brand = (product['brands'] as String? ?? '').split(',').first.trim();

      final baseTitleTr = rawNameTr.isNotEmpty ? rawNameTr : rawName;
      final baseTitleEn = rawName.isNotEmpty ? rawName : rawNameTr;
      if (baseTitleTr.isEmpty && baseTitleEn.isEmpty) return null;

      final fullNameTr =
          brand.isNotEmpty && !baseTitleTr.toLowerCase().contains(brand.toLowerCase())
              ? '$brand $baseTitleTr'
              : baseTitleTr;
      final fullNameEn =
          brand.isNotEmpty && !baseTitleEn.toLowerCase().contains(brand.toLowerCase())
              ? '$brand $baseTitleEn'
              : baseTitleEn;

      double readNum(String key) {
        final v = nutriments[key];
        if (v is num) return v.toDouble();
        if (v is String) return double.tryParse(v) ?? 0.0;
        return 0.0;
      }

      final kcal = readNum('energy-kcal_100g');
      final protein = readNum('proteins_100g');
      final carbs = readNum('carbohydrates_100g');
      final fat = readNum('fat_100g');
      final servingQty = double.tryParse(
        product['serving_quantity']?.toString() ?? '',
      );
      final grams = (servingQty != null && servingQty >= 10 && servingQty <= 1000)
          ? servingQty
          : 100.0;

      return Food(
        id: 'barcode_$cleaned',
        nameEn: fullNameEn,
        nameTr: fullNameTr,
        nutritionPer100g: MacronutrientValues(
          caloriesKcal: kcal > 0 ? kcal : (protein * 4 + carbs * 4 + fat * 9),
          proteinGrams: protein,
          carbsGrams: carbs,
          fatGrams: fat,
        ),
        defaultServing: FoodServing(
          labelEn: '${grams.toStringAsFixed(0)} g',
          labelTr: '${grams.toStringAsFixed(0)} g',
          grams: grams,
        ),
      );
    } catch (_) {
      return null;
    }
  }
}
