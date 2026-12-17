import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../application/profile_settings_controller.dart';
import '../application/user_api_key_controller.dart';
import '../domain/profile_settings_models.dart';

/// AI Provider & Personal BYOK API Key configuration sheet.
///
/// Allows each user to supply their own Gemini API key (stored locally on
/// device and sent securely via `X-User-Gemini-Api-Key`) so friends and
/// testers use their own AI quota instead of sharing the developer's key.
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
  late final TextEditingController _apiKeyController;
  bool _obscureApiKey = true;

  @override
  void initState() {
    super.initState();
    final aiSettings =
        ref.read(profileSettingsControllerProvider).aiProviderSettings;
    final userKeyState = ref.read(userApiKeyProvider);
    _selectedProvider = aiSettings.selectedProvider;
    _endpointController = TextEditingController(
      text: aiSettings.customEndpointHint ?? '',
    );
    _apiKeyController = TextEditingController(
      text: userKeyState.apiKey ?? '',
    );
  }

  @override
  void dispose() {
    _endpointController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final rawEndpoint = _endpointController.text.trim();
    final rawKey = _apiKeyController.text.trim();

    await ref.read(userApiKeyProvider.notifier).saveApiKey(rawKey);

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

  Future<void> _clearKey() async {
    _apiKeyController.clear();
    await ref.read(userApiKeyProvider.notifier).clearApiKey();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isTr = Localizations.localeOf(context).languageCode == 'tr';
    final userKeyState = ref.watch(userApiKeyProvider);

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
                Expanded(
                  child: Text(
                    isTr ? 'Kişisel API Anahtarı & AI' : 'Personal API Key & AI',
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
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: userKeyState.hasCustomKey
                    ? colorScheme.secondary.withValues(alpha: 0.12)
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: userKeyState.hasCustomKey
                      ? colorScheme.secondary.withValues(alpha: 0.35)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    userKeyState.hasCustomKey
                        ? Icons.vpn_key_rounded
                        : Icons.cloud_outlined,
                    size: 18,
                    color: userKeyState.hasCustomKey
                        ? colorScheme.secondary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      userKeyState.hasCustomKey
                          ? (isTr
                              ? 'Kişisel anahtar aktif (${userKeyState.maskedKey})'
                              : 'Personal key active (${userKeyState.maskedKey})')
                          : (isTr
                              ? 'Varsayılan sunucu kotası kullanılıyor'
                              : 'Using default server quota'),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: userKeyState.hasCustomKey
                            ? colorScheme.secondary
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('ai_provider_user_api_key_field'),
              controller: _apiKeyController,
              obscureText: _obscureApiKey,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: isTr
                    ? 'Kişisel Gemini API Anahtarı (İsteğe Bağlı)'
                    : 'Personal Gemini API Key (Optional)',
                hintText: 'AIza...',
                helperText: isTr
                    ? 'Yalnızca cihazında saklanır; kendi AI kotanı kullanmanı sağlar.'
                    : 'Stored only on your device so you use your own AI quota.',
                border: const OutlineInputBorder(),
                suffixIcon: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: _obscureApiKey
                          ? (isTr ? 'Göster' : 'Show')
                          : (isTr ? 'Gizle' : 'Hide'),
                      icon: Icon(
                        _obscureApiKey
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                      onPressed: () =>
                          setState(() => _obscureApiKey = !_obscureApiKey),
                    ),
                    if (_apiKeyController.text.isNotEmpty)
                      IconButton(
                        key: const Key('ai_provider_clear_key_button'),
                        tooltip: isTr ? 'Anahtarı Sil' : 'Clear Key',
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: colorScheme.error,
                        ),
                        onPressed: _clearKey,
                      ),
                  ],
                ),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 14),
            Text(
              isTr ? 'Sağlayıcı' : 'Provider',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final provider in AiProviderType.values) ...[
              InkWell(
                key: ValueKey('ai_provider_option_${provider.storageKey}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _selectedProvider = provider),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 7,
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
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          provider.localizedTitle(l10n),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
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
            const SizedBox(height: 16),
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
