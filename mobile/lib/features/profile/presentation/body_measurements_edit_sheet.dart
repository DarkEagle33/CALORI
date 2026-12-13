import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../analytics/application/analytics_controller.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../application/profile_settings_controller.dart';
import '../domain/profile_settings_models.dart';

/// Bottom sheet for editing canonical body measurements (`currentWeightKg`,
/// `heightCm`, and optional `waistCm`, `hipCm`, `neckCm`, `bodyFatPercentage`).
///
/// Synchronizes current weight with [AnalyticsController] without creating
/// duplicate weight records, and preserves optional `null` fields.
class BodyMeasurementsEditSheet extends ConsumerStatefulWidget {
  const BodyMeasurementsEditSheet({super.key});

  @override
  ConsumerState<BodyMeasurementsEditSheet> createState() =>
      _BodyMeasurementsEditSheetState();
}

class _BodyMeasurementsEditSheetState
    extends ConsumerState<BodyMeasurementsEditSheet> {
  late final TextEditingController _weightController;
  late final TextEditingController _heightController;
  late final TextEditingController _waistController;
  late final TextEditingController _hipController;
  late final TextEditingController _neckController;
  late final TextEditingController _bodyFatController;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final record = ref.read(onboardingControllerProvider).completedRecord;
    final analyticsState = ref.read(analyticsControllerProvider);
    final unitSystem = ref.read(profileSettingsControllerProvider).unitSystem;

    final latestWeightKg = analyticsState.weightHistory.measurements.isNotEmpty
        ? analyticsState.weightHistory.measurements.last.weightKg
        : (record?.bodyMeasurements.currentWeightKg ?? 70.0);
    final heightCm = record?.userProfile.heightCm ?? 175.0;
    final body = record?.bodyMeasurements;

    _weightController = TextEditingController(
      text: UnitConverter.weightInputString(latestWeightKg, unitSystem),
    );
    _heightController = TextEditingController(
      text: UnitConverter.lengthInputString(heightCm, unitSystem),
    );
    _waistController = TextEditingController(
      text: body?.waistCm != null
          ? UnitConverter.lengthInputString(body!.waistCm!, unitSystem)
          : '',
    );
    _hipController = TextEditingController(
      text: body?.hipCm != null
          ? UnitConverter.lengthInputString(body!.hipCm!, unitSystem)
          : '',
    );
    _neckController = TextEditingController(
      text: body?.neckCm != null
          ? UnitConverter.lengthInputString(body!.neckCm!, unitSystem)
          : '',
    );
    _bodyFatController = TextEditingController(
      text: body?.bodyFatPercentage != null
          ? body!.bodyFatPercentage!.toStringAsFixed(1)
          : '',
    );
  }

  @override
  void dispose() {
    _weightController.dispose();
    _heightController.dispose();
    _waistController.dispose();
    _hipController.dispose();
    _neckController.dispose();
    _bodyFatController.dispose();
    super.dispose();
  }

  void _clearOptionalFields() {
    setState(() {
      _waistController.clear();
      _hipController.clear();
      _neckController.clear();
      _bodyFatController.clear();
      _errorMessage = null;
    });
  }

  Future<void> _save(
    AppLocalizations l10n,
    MeasurementUnitSystem unitSystem,
  ) async {
    final canonicalWeightKg = UnitConverter.parseWeightInputToCanonicalKg(
      _weightController.text,
      unitSystem,
    );
    final canonicalHeightCm = UnitConverter.parseLengthInputToCanonicalCm(
      _heightController.text,
      unitSystem,
    );

    if (canonicalWeightKg == null ||
        !OnboardingInputValidator.isValidWeightKg(
          canonicalWeightKg.toString(),
        )) {
      setState(() => _errorMessage = l10n.onboardingErrorWeight);
      return;
    }
    if (canonicalHeightCm == null ||
        !OnboardingInputValidator.isValidHeightCm(
          canonicalHeightCm.toString(),
        )) {
      setState(() => _errorMessage = l10n.onboardingErrorHeight);
      return;
    }

    final rawWaist = _waistController.text.trim();
    final canonicalWaistCm = rawWaist.isEmpty
        ? null
        : UnitConverter.parseLengthInputToCanonicalCm(rawWaist, unitSystem);
    if (rawWaist.isNotEmpty &&
        (canonicalWaistCm == null ||
            canonicalWaistCm < 40.0 ||
            canonicalWaistCm > 200.0)) {
      setState(
        () => _errorMessage = l10n.onboardingErrorOptionalWaist,
      );
      return;
    }

    final rawHip = _hipController.text.trim();
    final canonicalHipCm = rawHip.isEmpty
        ? null
        : UnitConverter.parseLengthInputToCanonicalCm(rawHip, unitSystem);
    if (rawHip.isNotEmpty &&
        (canonicalHipCm == null ||
            canonicalHipCm < 50.0 ||
            canonicalHipCm > 220.0)) {
      setState(
        () => _errorMessage = l10n.onboardingErrorOptionalHip,
      );
      return;
    }

    final rawNeck = _neckController.text.trim();
    final canonicalNeckCm = rawNeck.isEmpty
        ? null
        : UnitConverter.parseLengthInputToCanonicalCm(rawNeck, unitSystem);
    if (rawNeck.isNotEmpty &&
        (canonicalNeckCm == null ||
            canonicalNeckCm < 20.0 ||
            canonicalNeckCm > 70.0)) {
      setState(
        () => _errorMessage = l10n.onboardingErrorOptionalNeck,
      );
      return;
    }

    final rawBodyFat = _bodyFatController.text.trim();
    final bodyFatPct = OnboardingInputValidator.parseOptionalDouble(rawBodyFat);
    if (rawBodyFat.isNotEmpty &&
        (bodyFatPct == null || bodyFatPct < 3.0 || bodyFatPct > 65.0)) {
      setState(
        () => _errorMessage = l10n.onboardingErrorOptionalBodyFat,
      );
      return;
    }

    // 1. Update canonical onboarding record
    final updated = await ref
        .read(onboardingControllerProvider.notifier)
        .updateCompletedBodyMeasurements(
          currentWeightKg: canonicalWeightKg,
          heightCm: canonicalHeightCm,
          waistCm: canonicalWaistCm,
          hipCm: canonicalHipCm,
          neckCm: canonicalNeckCm,
          bodyFatPercentage: bodyFatPct,
        );

    if (updated == null) {
      return;
    }

    // 2. Synchronize current weight into AnalyticsRepository without creating duplicates
    await ref
        .read(analyticsControllerProvider.notifier)
        .syncCurrentWeightFromProfile(weightKg: canonicalWeightKg);

    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final unitSystem = ref.watch(profileSettingsControllerProvider).unitSystem;
    final weightUnitSuffix =
        unitSystem == MeasurementUnitSystem.metric ? 'kg' : 'lb';
    final lengthUnitSuffix =
        unitSystem == MeasurementUnitSystem.metric ? 'cm' : 'in';

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.profileEditMeasurementsAction,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('profile_measurements_clear_optional_button'),
                  onPressed: _clearOptionalFields,
                  child: Text(l10n.profileClearOptionalMeasurementsAction),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_errorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onErrorContainer,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_weight_field'),
                    controller: _weightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelWeight} ($weightUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_height_field'),
                    controller: _heightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelHeight} ($lengthUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_waist_field'),
                    controller: _waistController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelWaist} ($lengthUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_hip_field'),
                    controller: _hipController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelHip} ($lengthUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_neck_field'),
                    controller: _neckController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelNeck} ($lengthUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('profile_measurements_body_fat_field'),
                    controller: _bodyFatController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: '${l10n.profileLabelBodyFat} (%)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('profile_measurements_save_button'),
              onPressed: () => _save(l10n, unitSystem),
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.nutritionSaveChangesAction),
            ),
          ],
        ),
      ),
    );
  }
}
