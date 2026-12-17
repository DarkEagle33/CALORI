import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../../activity/application/activity_controller.dart';
import '../../nutrition/application/hydration_settings_controller.dart';
import '../../nutrition/application/nutrition_controller.dart';
import '../../workout/application/workout_controller.dart';
import '../application/companion_controller.dart';
import '../application/kibo_chat_controller.dart';
import '../domain/companion_models.dart';
import '../domain/kibo_action_models.dart';
import '../domain/kibo_chat_models.dart';
import 'kibo_character_avatar.dart';
import 'kibo_weekly_report_sheet.dart';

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

    final nutritionState = ref.watch(nutritionControllerProvider);
    final hydrationSettings = ref.watch(hydrationSettingsProvider);
    final waterMl = nutritionState.dailySummary.waterIntakeMl;
    final waterTargetMl = hydrationSettings.resolveEffectiveTargetMl();
    final remainingWaterMl = (waterTargetMl - waterMl).clamp(0, waterTargetMl);
    final isTr = localeCode == 'tr';

    final suggestedPrompts = <String>[
      l10n.kiboChatPromptNutrition,
      l10n.kiboChatPromptProtein,
      l10n.kiboChatPromptActivity,
      l10n.kiboChatPromptWorkout,
      if (remainingWaterMl > 0)
        isTr
            ? 'Su hedefime $remainingWaterMl ml kaldı, nasıl tamamlayayım?'
            : 'I have $remainingWaterMl ml left for my water goal, any tips?',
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
              size: 42,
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
            key: const Key('kibo_weekly_report_button'),
            tooltip: Localizations.localeOf(context).languageCode == 'tr'
                ? 'Haftalık Rapor'
                : 'Weekly Report',
            onPressed: () => KiboWeeklyReportSheet.show(context),
            icon: const Icon(Icons.insights_rounded),
          ),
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
                    const SizedBox(height: 10),

                    // Proactive Daily Briefing Card (Live Calories, Protein, Water & Activity)
                    _KiboDailyBriefingCard(
                      isTr: isTr,
                      caloriesKcal:
                          nutritionState.dailySummary.dailyTotals.caloriesKcal,
                      proteinGrams:
                          nutritionState.dailySummary.dailyTotals.proteinGrams,
                      waterMl: waterMl,
                      waterTargetMl: waterTargetMl,
                      activityMinutes: ref
                          .watch(activityControllerProvider)
                          .totalDurationMinutes,
                      workoutSets: ref
                          .watch(workoutControllerProvider)
                          .todaySummary
                          .totalCompletedSets,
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
                      if (message.proposedActions.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        for (final action in message.proposedActions)
                          if (action.status != KiboActionStatus.dismissed) ...[
                            Padding(
                              padding: const EdgeInsets.only(left: 40),
                              child: _KiboProposedActionCard(
                                action: action,
                                languageCode: localeCode,
                                onConfirm: () => ref
                                    .read(kiboChatControllerProvider.notifier)
                                    .executeProposedAction(
                                      messageId: message.id,
                                      actionId: action.id,
                                    ),
                                onDismiss: () => ref
                                    .read(kiboChatControllerProvider.notifier)
                                    .dismissProposedAction(
                                      messageId: message.id,
                                      actionId: action.id,
                                    ),
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                      ],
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
                        IconButton.filledTonal(
                          key: const Key('kibo_voice_command_button'),
                          tooltip: localeCode == 'tr'
                              ? 'Sesli Komut / Hızlı Dikte'
                              : 'Voice Command / Quick Dictation',
                          onPressed: chatState.isLoading
                              ? null
                              : () async {
                                  final isTr = localeCode == 'tr';
                                  final voiceCtrl = TextEditingController();
                                  final result = await showModalBottomSheet<String>(
                                    context: context,
                                    isScrollControlled: true,
                                    useSafeArea: true,
                                    builder: (sheetCtx) => Padding(
                                      padding: EdgeInsets.only(
                                        left: 20,
                                        right: 20,
                                        top: 18,
                                        bottom: MediaQuery.of(sheetCtx)
                                                .viewInsets
                                                .bottom +
                                            24,
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.mic_rounded,
                                                color: colorScheme.primary,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  isTr
                                                      ? 'Kibo Sesli Komut'
                                                      : 'Kibo Voice Command',
                                                  style: theme
                                                      .textTheme.titleMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w800,
                                                  ),
                                                ),
                                              ),
                                              IconButton(
                                                onPressed: () =>
                                                    Navigator.of(sheetCtx)
                                                        .pop(),
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          TextField(
                                            key: const Key(
                                              'kibo_voice_dictation_field',
                                            ),
                                            controller: voiceCtrl,
                                            autofocus: true,
                                            textInputAction:
                                                TextInputAction.send,
                                            onSubmitted: (v) =>
                                                Navigator.of(sheetCtx)
                                                    .pop(v.trim()),
                                            decoration: InputDecoration(
                                              hintText: isTr
                                                  ? 'Klavyedeki mikrofona basıp söyle...'
                                                  : 'Tap keyboard mic and speak...',
                                              border:
                                                  const OutlineInputBorder(),
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              for (final cmd in isTr
                                                  ? const [
                                                      'Akşam yemeğinde 1 adet kıymalı pide yedim',
                                                      '4x10 60 kg bench press yaptım',
                                                      '500 ml su içtim',
                                                    ]
                                                  : const [
                                                      'I ate 200g chicken breast for dinner',
                                                      '4x10 60 kg bench press',
                                                      'Drank 500 ml water',
                                                    ])
                                                ActionChip(
                                                  label: Text(cmd),
                                                  onPressed: () =>
                                                      Navigator.of(sheetCtx)
                                                          .pop(cmd),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 12),
                                          FilledButton.icon(
                                            onPressed: () =>
                                                Navigator.of(sheetCtx).pop(
                                              voiceCtrl.text.trim(),
                                            ),
                                            icon: const Icon(Icons.send_rounded),
                                            label: Text(
                                              isTr
                                                  ? 'Kibo\'ya Gönder'
                                                  : 'Send to Kibo',
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                  if (result != null && result.isNotEmpty) {
                                    await _submitText(result);
                                  }
                                },
                          icon: const Icon(Icons.mic_none_rounded, size: 20),
                        ),
                        const SizedBox(width: 6),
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

class _KiboDailyBriefingCard extends StatelessWidget {
  const _KiboDailyBriefingCard({
    required this.isTr,
    required this.caloriesKcal,
    required this.proteinGrams,
    required this.waterMl,
    required this.waterTargetMl,
    required this.activityMinutes,
    required this.workoutSets,
  });

  final bool isTr;
  final double caloriesKcal;
  final double proteinGrams;
  final int waterMl;
  final int waterTargetMl;
  final int activityMinutes;
  final int workoutSets;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final waterRemaining = (waterTargetMl - waterMl).clamp(0, waterTargetMl);

    return Container(
      key: const ValueKey('kibo_daily_briefing_card'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens?.mutedSurface.withValues(alpha: 0.72) ??
            colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Text(
                isTr ? 'Bugünkü Canlı Özetin' : 'Today\'s Live Snapshot',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _BriefingStat(
                label: isTr ? 'Kalori' : 'Calories',
                value: '${caloriesKcal.round()} kcal',
              ),
              _BriefingStat(
                label: isTr ? 'Protein' : 'Protein',
                value: '${proteinGrams.round()} g',
              ),
              _BriefingStat(
                label: isTr ? 'Su' : 'Water',
                value: '${(waterMl / 1000).toStringAsFixed(1)} L',
              ),
              _BriefingStat(
                label: isTr ? 'Hareket' : 'Active',
                value: workoutSets > 0
                    ? '$workoutSets set'
                    : '$activityMinutes${isTr ? ' dk' : 'm'}',
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            waterRemaining > 0
                ? (isTr
                    ? 'İpucu: "Akşam yemeğinde 2 adet kıymalı pide yedim", "500 ml su içtim" veya "4x10 60 kg bench press yaptım" yazarak doğrudan kayıt ekleyebilirsin.'
                    : 'Tip: Tell me what you ate, drank, or lifted (e.g. "I drank 500 ml water" or "4x10 60 kg bench press") to log it in 1 tap.')
                : (isTr
                    ? 'Harika! Bugünkü su hedefin tamamlandı. Öğün veya antrenman eklemek için bana yazman yeterli.'
                    : 'Awesome! Daily hydration goal reached. Just tell me any meal or workout to log it.'),
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _BriefingStat extends StatelessWidget {
  const _BriefingStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _KiboProposedActionCard extends StatelessWidget {
  const _KiboProposedActionCard({
    required this.action,
    required this.languageCode,
    required this.onConfirm,
    required this.onDismiss,
  });

  final KiboProposedAction action;
  final String languageCode;
  final VoidCallback onConfirm;
  final VoidCallback onDismiss;

  IconData _iconForType(KiboActionType type) {
    switch (type) {
      case KiboActionType.logMeal:
        return Icons.restaurant_rounded;
      case KiboActionType.logWater:
        return Icons.water_drop_rounded;
      case KiboActionType.logWorkoutExercise:
        return Icons.fitness_center_rounded;
      case KiboActionType.updateHydrationTarget:
      case KiboActionType.toggleActiveDayBoost:
        return Icons.tune_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final isTr = languageCode == 'tr';
    final isApplied = action.status == KiboActionStatus.applied;
    final isApplying = action.status == KiboActionStatus.applying;

    final accent = action.type == KiboActionType.logWater ||
            action.type == KiboActionType.updateHydrationTarget
        ? (tokens?.hydrationAccent ?? colorScheme.primary)
        : colorScheme.primary;

    return Container(
      key: ValueKey('kibo_action_card_${action.id}'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isApplied
            ? colorScheme.primaryContainer.withValues(alpha: 0.45)
            : (tokens?.cardSurface ?? colorScheme.surface),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isApplied
              ? colorScheme.primary.withValues(alpha: 0.5)
              : accent.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isApplied ? Icons.check_circle_rounded : _iconForType(action.type),
              color: accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  action.localizedTitle(languageCode),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  action.localizedSubtitle(languageCode),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (isApplied)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isTr ? '✓ Eklendi' : '✓ Applied',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else ...[
            FilledButton(
              key: ValueKey('kibo_action_confirm_${action.id}'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: isApplying ? null : onConfirm,
              child: isApplying
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(action.localizedConfirmLabel(languageCode)),
            ),
            IconButton(
              key: ValueKey('kibo_action_dismiss_${action.id}'),
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: isApplying ? null : onDismiss,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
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
