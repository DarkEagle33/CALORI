import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../application/nutrition_controller.dart';
import '../domain/barcode_lookup_service.dart';
import '../domain/nutrition_models.dart';
import 'food_search_sheet.dart';

/// Compact bottom sheet for looking up packaged food nutrition by EAN/UPC
/// barcode via Open Food Facts and logging it in one tap.
class BarcodeScannerSheet extends ConsumerStatefulWidget {
  const BarcodeScannerSheet({
    super.key,
    this.initialCategory = MealCategory.snacks,
  });

  final MealCategory initialCategory;

  static Future<void> show(
    BuildContext context, {
    MealCategory initialCategory = MealCategory.snacks,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => BarcodeScannerSheet(initialCategory: initialCategory),
    );
  }

  @override
  ConsumerState<BarcodeScannerSheet> createState() =>
      _BarcodeScannerSheetState();
}

class _BarcodeScannerSheetState extends ConsumerState<BarcodeScannerSheet> {
  final _barcodeController = TextEditingController();
  final _gramsController = TextEditingController(text: '100');
  final _service = BarcodeLookupService();

  late MealCategory _selectedCategory;
  Food? _foundFood;
  bool _isLoading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  void dispose() {
    _barcodeController.dispose();
    _gramsController.dispose();
    super.dispose();
  }

  Future<void> _lookup(String raw) async {
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    setState(() {
      _isLoading = true;
      _errorText = null;
      _foundFood = null;
    });
    final result = await _service.lookupBarcode(raw);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      if (result == null) {
        _errorText = isTr
            ? 'Bu barkod için ürün bulunamadı. Barkodu kontrol et veya elle besin ekle.'
            : 'Product not found for this barcode.';
      } else {
        _foundFood = result;
        _gramsController.text =
            result.defaultServing.grams.toStringAsFixed(0);
      }
    });
  }

  Future<void> _logFoundFood() async {
    final food = _foundFood;
    if (food == null) return;
    final grams = double.tryParse(_gramsController.text.trim()) ??
        food.defaultServing.grams;
    final ok = await ref
        .read(nutritionControllerProvider.notifier)
        .addFoodToMeal(
          food: food,
          portionGrams: grams > 0 ? grams : food.defaultServing.grams,
          category: _selectedCategory,
        );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final lang = Localizations.localeOf(context).languageCode;
    final isTr = lang == 'tr';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.qr_code_scanner_rounded, color: colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isTr ? 'Barkod ile Ürün Ara' : 'Barcode Product Lookup',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const ValueKey('barcode_input_field'),
                    controller: _barcodeController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: isTr ? 'Barkod Numarası (EAN-13)' : 'Barcode (EAN/UPC)',
                      hintText: '869...',
                      border: const OutlineInputBorder(),
                      isDense: true,
                    ),
                    onSubmitted: _lookup,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  key: const ValueKey('barcode_search_button'),
                  onPressed: _isLoading
                      ? null
                      : () => _lookup(_barcodeController.text),
                  child: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(isTr ? 'Sorgula' : 'Lookup'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sample in BarcodeLookupService.quickSampleBarcodes)
                  ActionChip(
                    key: ValueKey('barcode_sample_${sample.barcode}'),
                    avatar: const Icon(Icons.qr_code_2_rounded, size: 15),
                    label: Text(isTr ? sample.labelTr : sample.labelEn),
                    onPressed: () {
                      _barcodeController.text = sample.barcode;
                      _lookup(sample.barcode);
                    },
                  ),
              ],
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorText!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            if (_foundFood != null) ...[
              const SizedBox(height: 14),
              Container(
                key: const ValueKey('barcode_found_card'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _foundFood!.localizedName(lang),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '100g: ${_foundFood!.nutritionPer100g.caloriesKcal.toStringAsFixed(0)} kcal • '
                      'P ${_foundFood!.nutritionPer100g.proteinGrams.toStringAsFixed(1)}g • '
                      'K ${_foundFood!.nutritionPer100g.carbsGrams.toStringAsFixed(1)}g • '
                      'Y ${_foundFood!.nutritionPer100g.fatGrams.toStringAsFixed(1)}g',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const ValueKey('barcode_grams_field'),
                            controller: _gramsController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: isTr ? 'Miktar (g/ml)' : 'Amount (g/ml)',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: DropdownButtonFormField<MealCategory>(
                            initialValue: _selectedCategory,
                            decoration: InputDecoration(
                              labelText: isTr ? 'Öğün' : 'Meal',
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              for (final cat in MealCategory.values)
                                DropdownMenuItem(
                                  value: cat,
                                  child: Text(
                                    localizedMealCategoryName(l10n, cat),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => _selectedCategory = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        key: const ValueKey('barcode_add_food_button'),
                        onPressed: _logFoundFood,
                        icon: const Icon(Icons.add_rounded),
                        label: Text(isTr ? 'Öğüne Ekle' : 'Add to Meal'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
