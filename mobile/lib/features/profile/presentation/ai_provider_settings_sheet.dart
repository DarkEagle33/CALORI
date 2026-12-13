import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../application/profile_settings_controller.dart';
import '../domain/profile_settings_models.dart';

/// Architecture-only AI Provider Configuration sheet.
///
/// Supports selecting the target provider slot (`OpenAI`, `Google Gemini`,
/// `Custom API Provider`) and optional non-secret backend proxy endpoint hint.
/// Never accepts, stores, or logs API keys in plain text.
class AiProviderSettingsSheet extends ConsumerStatefulWidget {
  const AiProviderSettingsSheet({super.key});

  @override
  ConsumerState<AiProviderSettingsSheet> createState() =>
      _AiProviderSettingsSheetState();
}

class _AiProviderSettingsSheetState
    extends ConsumerState<AiProviderSettingsSheet> {
  late AiProviderType _selectedProvider;
  late final TextEditingController _endpointController;

  @override
  void initState() {
    super.initState();
    final aiSettings =
        ref.read(profileSettingsControllerProvider).aiProviderSettings;
    _selectedProvider = aiSettings.selectedProvider;
    _endpointController = TextEditingController(
      text: aiSettings.customEndpointHint ?? '',
    );
  }

  @override
  void dispose() {
    _endpointController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawEndpoint = _endpointController.text.trim();
    final updated = AiProviderSettingsState(
      selectedProvider: _selectedProvider,
      connectionStatus: AiProviderConnectionStatus.disconnectedNotConfigured,
      customEndpointHint: rawEndpoint.isEmpty ? null : rawEndpoint,
    );
    await ref
        .read(profileSettingsControllerProvider.notifier)
        .updateAiProviderSettings(updated);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
                    l10n.profileAiProviderEntry,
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
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.link_off_rounded,
                    size: 18,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.profileAiProviderStatusDisconnected,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.profileAiProviderBackendNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l10n.profileAiProviderNoLiveCallsNote,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            for (final provider in AiProviderType.values) ...[
              InkWell(
                key: ValueKey('ai_provider_option_${provider.storageKey}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedProvider = provider),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 8,
                    horizontal: 4,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _selectedProvider == provider
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: _selectedProvider == provider
                            ? colorScheme.primary
                            : colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              provider.localizedTitle(l10n),
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              l10n.profileAiProviderStatusDisconnected,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_selectedProvider == AiProviderType.customApi) ...[
              const SizedBox(height: 8),
              TextField(
                key: const Key('ai_provider_custom_endpoint_field'),
                controller: _endpointController,
                decoration: InputDecoration(
                  labelText: l10n.profileAiProviderEndpointLabel,
                  hintText: 'https://api.calori.local/v1/ai-proxy',
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              key: const Key('ai_provider_save_button'),
              onPressed: _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(l10n.nutritionSaveChangesAction),
            ),
          ],
        ),
      ),
    );
  }
}
