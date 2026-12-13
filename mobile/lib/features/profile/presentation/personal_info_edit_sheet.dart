import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/domain/onboarding_models.dart';
import '../application/profile_settings_controller.dart';
import '../domain/profile_settings_models.dart';

/// Bottom sheet for editing Personal Information (`displayName`, `birthYear`,
/// `heightCm`, `energyEstimationMethod`, and `biologicalSex`).
class PersonalInfoEditSheet extends ConsumerStatefulWidget {
  const PersonalInfoEditSheet({super.key});

  @override
  ConsumerState<PersonalInfoEditSheet> createState() =>
      _PersonalInfoEditSheetState();
}

class _PersonalInfoEditSheetState extends ConsumerState<PersonalInfoEditSheet> {
  late final TextEditingController _nameController;
  late final TextEditingController _birthYearController;
  late final TextEditingController _heightController;
  late EnergyEstimationMethod _method;
  BiologicalSex? _sex;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    final record = ref.read(onboardingControllerProvider).completedRecord;
    final unitSystem = ref.read(profileSettingsControllerProvider).unitSystem;
    final profile = record?.userProfile;

    _nameController = TextEditingController(text: profile?.displayName ?? '');
    _birthYearController = TextEditingController(
      text: profile != null ? profile.birthYear.toString() : '',
    );
    _heightController = TextEditingController(
      text: profile != null
          ? UnitConverter.lengthInputString(profile.heightCm, unitSystem)
          : '',
    );
    _method =
        profile?.energyEstimationMethod ?? EnergyEstimationMethod.weightBased;
    _sex = profile?.biologicalSex;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _birthYearController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  Future<void> _save(
    AppLocalizations l10n,
    MeasurementUnitSystem unitSystem,
  ) async {
    final name = _nameController.text.trim();
    final birthYearText = _birthYearController.text.trim();
    final canonicalHeightCm = UnitConverter.parseLengthInputToCanonicalCm(
      _heightController.text,
      unitSystem,
    );

    if (!OnboardingInputValidator.isValidDisplayName(name)) {
      setState(() => _errorMessage = l10n.onboardingErrorName);
      return;
    }
    if (!OnboardingInputValidator.isValidBirthYear(birthYearText)) {
      setState(() => _errorMessage = l10n.onboardingErrorBirthYear);
      return;
    }
    if (canonicalHeightCm == null ||
        !OnboardingInputValidator.isValidHeightCm(
          canonicalHeightCm.toString(),
        )) {
      setState(() => _errorMessage = l10n.onboardingErrorHeight);
      return;
    }
    if (_method.requiresBiologicalSex && _sex == null) {
      setState(() => _errorMessage = l10n.onboardingErrorSexRequired);
      return;
    }

    final updated = await ref
        .read(onboardingControllerProvider.notifier)
        .updateCompletedPersonalInfo(
          displayName: name,
          birthYear: int.parse(birthYearText),
          heightCm: canonicalHeightCm,
          energyEstimationMethod: _method,
          biologicalSex: _method.requiresBiologicalSex ? _sex : null,
        );

    if (updated != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final unitSystem = ref.watch(profileSettingsControllerProvider).unitSystem;
    final heightUnitSuffix =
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
                    l10n.profileEditPersonalInfoAction,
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
            TextField(
              key: const Key('profile_edit_name_field'),
              controller: _nameController,
              decoration: InputDecoration(
                labelText: l10n.onboardingDisplayNameLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('profile_edit_birth_year_field'),
                    controller: _birthYearController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.onboardingBirthYearLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: const Key('profile_edit_height_field'),
                    controller: _heightController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText:
                          '${l10n.profileLabelHeight} ($heightUnitSuffix)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              l10n.onboardingEnergyMethodLabel,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  key: const Key('profile_edit_method_weight'),
                  label: Text(l10n.onboardingMethodWeightBased),
                  selected: _method == EnergyEstimationMethod.weightBased,
                  onSelected: (_) {
                    setState(() {
                      _method = EnergyEstimationMethod.weightBased;
                    });
                  },
                ),
                ChoiceChip(
                  key: const Key('profile_edit_method_lean_mass'),
                  label: Text(l10n.onboardingMethodLeanMass),
                  selected: _method == EnergyEstimationMethod.leanMassBased,
                  onSelected: (_) {
                    setState(() {
                      _method = EnergyEstimationMethod.leanMassBased;
                      _sex = null;
                    });
                  },
                ),
              ],
            ),
            if (_method.requiresBiologicalSex) ...[
              const SizedBox(height: 12),
              Text(
                l10n.profileLabelSex,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    key: const Key('profile_edit_sex_female'),
                    label: Text(l10n.onboardingSexFemale),
                    selected: _sex == BiologicalSex.female,
                    onSelected: (_) =>
                        setState(() => _sex = BiologicalSex.female),
                  ),
                  ChoiceChip(
                    key: const Key('profile_edit_sex_male'),
                    label: Text(l10n.onboardingSexMale),
                    selected: _sex == BiologicalSex.male,
                    onSelected: (_) =>
                        setState(() => _sex = BiologicalSex.male),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('profile_personal_info_save_button'),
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
