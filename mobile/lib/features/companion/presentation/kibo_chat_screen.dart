import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/companion_controller.dart';
import '../application/kibo_chat_controller.dart';
import '../domain/companion_models.dart';
import '../domain/kibo_chat_models.dart';
import 'kibo_character_avatar.dart';

/// Dedicated Kibo AI Companion chat screen using CALORI's existing theme,
/// localization, responsive layout, and Riverpod state management.
class KiboChatScreen extends ConsumerStatefulWidget {
  const KiboChatScreen({super.key});

  static Future<void> open(BuildContext context) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const KiboChatScreen(),
      ),
    );
  }

  @override
  ConsumerState<KiboChatScreen> createState() => _KiboChatScreenState();
}

class _KiboChatScreenState extends ConsumerState<KiboChatScreen> {
  final TextEditingController _inputController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  bool _hasNonEmptyInput = false;

  @override
  void initState() {
    super.initState();
    _inputController.addListener(_onInputChanged);
  }

  @override
  void dispose() {
    _inputController
      ..removeListener(_onInputChanged)
      ..dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _onInputChanged() {
    final nextHasText = _inputController.text.trim().isNotEmpty;
    if (nextHasText != _hasNonEmptyInput) {
      setState(() {
        _hasNonEmptyInput = nextHasText;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _submitText(String rawText) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return;

    final chatState = ref.read(kiboChatControllerProvider);
    if (chatState.isLoading) return;

    final localeCode = Localizations.localeOf(context).languageCode;
    _inputController.clear();
    _scrollToBottom();

    await ref
        .read(kiboChatControllerProvider.notifier)
        .sendMessage(trimmed, appLocaleCode: localeCode);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final companionState = ref.watch(kiboCompanionProvider);
    final chatState = ref.watch(kiboChatControllerProvider);
    final localeCode = Localizations.localeOf(context).languageCode;

    ref.listen<KiboChatState>(kiboChatControllerProvider, (previous, next) {
      final prevLen = previous?.messages.length ?? 0;
      if (next.messages.length != prevLen ||
          next.isLoading != (previous?.isLoading ?? false) ||
          next.hasError != (previous?.hasError ?? false)) {
        _scrollToBottom();
      }
    });

    final suggestedPrompts = <String>[
      l10n.kiboChatPromptNutrition,
      l10n.kiboChatPromptProtein,
      l10n.kiboChatPromptActivity,
      l10n.kiboChatPromptWorkout,
    ];

    final canSend = _hasNonEmptyInput && !chatState.isLoading;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            KiboCharacterSlot(
              animationState: chatState.isLoading
                  ? KiboAnimationState.thinking
                  : companionState.animationState,
              expression: chatState.isLoading
                  ? KiboFacialExpression.curious
                  : companionState.expression,
              size: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.aiAssistantTitle,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    l10n.kiboChatSubtitle,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            key: const Key('kibo_clear_chat_button'),
            tooltip: l10n.kiboChatClearTooltip,
            onPressed: chatState.isLoading
                ? null
                : () => ref
                    .read(kiboChatControllerProvider.notifier)
                    .clearConversation(),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 840),
          child: Column(
            children: [
              // Conversation timeline
              Expanded(
                child: ListView(
                  key: const Key('kibo_message_list'),
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  children: [
                    // Welcome / Cleared Empty-State Card
                    _KiboWelcomeHeader(
                      l10n: l10n,
                      companionState: companionState,
                      isClearedState:
                          chatState.hasClearedConversation && chatState.isEmpty,
                    ),
                    const SizedBox(height: 12),

                    // Suggested Prompts (visible when conversation is empty)
                    if (chatState.isEmpty) ...[
                      Wrap(
                        key: const Key('kibo_suggested_prompts'),
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < suggestedPrompts.length; i++)
                            ActionChip(
                              key: Key('kibo_suggested_prompt_$i'),
                              avatar: Icon(
                                Icons.auto_awesome_rounded,
                                size: 16,
                                color: colorScheme.primary,
                              ),
                              label: Text(suggestedPrompts[i]),
                              onPressed: chatState.isLoading
                                  ? null
                                  : () => _submitText(suggestedPrompts[i]),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Message History
                    for (final message in chatState.messages) ...[
                      _KiboMessageBubble(message: message),
                      const SizedBox(height: 10),
                    ],

                    // Loading Indicator Bubble
                    if (chatState.isLoading) ...[
                      _KiboLoadingBubble(label: l10n.kiboChatThinking),
                      const SizedBox(height: 10),
                    ],

                    // Error & Retry Banner
                    if (chatState.hasError) ...[
                      _KiboErrorBanner(
                        message: chatState.errorMessage!,
                        retryLabel: l10n.kiboChatRetryAction,
                        onRetry: () => ref
                            .read(kiboChatControllerProvider.notifier)
                            .retryLastMessage(appLocaleCode: localeCode),
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),

              // Compact suggested prompts strip when conversation already has messages
              if (!chatState.isEmpty && !chatState.isLoading)
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: suggestedPrompts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, index) {
                      final prompt = suggestedPrompts[index];
                      return ActionChip(
                        key: Key('kibo_quick_prompt_$index'),
                        label: Text(
                          prompt,
                          style: theme.textTheme.labelMedium,
                        ),
                        onPressed: () => _submitText(prompt),
                      );
                    },
                  ),
                ),

              // Message Composer
              Container(
                decoration: BoxDecoration(
                  color: tokens?.cardSurface ?? colorScheme.surface,
                  border: Border(
                    top: BorderSide(
                      color: tokens?.borderOutline ?? theme.dividerColor,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('kibo_message_input'),
                            controller: _inputController,
                            focusNode: _inputFocusNode,
                            minLines: 1,
                            maxLines: 4,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (value) {
                              if (canSend) {
                                _submitText(value);
                              }
                            },
                            decoration: InputDecoration(
                              hintText: l10n.kiboChatInputHint,
                              filled: true,
                              fillColor: tokens?.mutedSurface ??
                                  colorScheme.surfaceContainerHighest,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: tokens?.borderOutline ??
                                      colorScheme.outline,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(18),
                                borderSide: BorderSide(
                                  color: tokens?.borderOutline ??
                                      colorScheme.outline,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('kibo_send_button'),
                          onPressed: canSend
                              ? () => _submitText(_inputController.text)
                              : null,
                          style: FilledButton.styleFrom(
                            shape: const CircleBorder(),
                            padding: const EdgeInsets.all(14),
                            minimumSize: const Size(48, 48),
                          ),
                          child: Tooltip(
                            message: l10n.kiboChatSendTooltip,
                            child: const Icon(Icons.send_rounded, size: 20),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KiboWelcomeHeader extends StatelessWidget {
  const _KiboWelcomeHeader({
    required this.l10n,
    required this.companionState,
    required this.isClearedState,
  });

  final AppLocalizations l10n;
  final KiboCompanionState companionState;
  final bool isClearedState;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Container(
      key: Key(isClearedState ? 'kibo_empty_state_card' : 'kibo_welcome_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outline,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          KiboCharacterSlot(
            animationState: isClearedState
                ? KiboAnimationState.idle
                : companionState.animationState,
            expression: isClearedState
                ? KiboFacialExpression.calm
                : companionState.expression,
            size: 52,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      isClearedState
                          ? l10n.kiboChatClearedTitle
                          : l10n.kiboName,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: KiboCharacterColors.outfitForestGreen
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        l10n.kiboChatLocalModeBadge,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: KiboCharacterColors.outfitForestGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isClearedState
                      ? l10n.kiboChatClearedSubtitle
                      : l10n.kiboChatWelcomeMessage,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _KiboMessageBubble extends StatelessWidget {
  const _KiboMessageBubble({required this.message});

  final KiboChatMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isUser = message.isUser;

    return Row(
      key: Key('kibo_msg_${message.id}'),
      mainAxisAlignment:
          isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!isUser) ...[
          KiboCharacterSlot(
            animationState:
                message.recommendedAnimationState ?? KiboAnimationState.happy,
            expression:
                message.recommendedExpression ?? KiboFacialExpression.cheerful,
            size: 32,
          ),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 560),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isUser
                  ? colorScheme.primary
                  : (tokens?.cardSurface ?? colorScheme.surfaceContainerHigh),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(isUser ? 18 : 4),
                bottomRight: Radius.circular(isUser ? 4 : 18),
              ),
              border: isUser
                  ? null
                  : Border.all(
                      color: tokens?.borderOutline ?? colorScheme.outline,
                    ),
            ),
            child: SelectableText(
              message.content,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUser ? colorScheme.onPrimary : colorScheme.onSurface,
                height: 1.38,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _KiboLoadingBubble extends StatelessWidget {
  const _KiboLoadingBubble({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();

    return Row(
      key: const Key('kibo_loading_indicator'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const KiboCharacterSlot(
          animationState: KiboAnimationState.thinking,
          expression: KiboFacialExpression.curious,
          size: 32,
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: tokens?.mutedSurface ?? colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 14,
                height: 14,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _KiboErrorBanner extends StatelessWidget {
  const _KiboErrorBanner({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      key: const Key('kibo_error_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            color: colorScheme.onErrorContainer,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onErrorContainer,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            key: const Key('kibo_retry_button'),
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(retryLabel),
          ),
        ],
      ),
    );
  }
}
