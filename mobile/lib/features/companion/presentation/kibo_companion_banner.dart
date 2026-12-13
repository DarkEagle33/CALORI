import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/calori_theme_palette.dart';
import '../application/companion_controller.dart';
import '../domain/companion_models.dart';
import 'kibo_character_avatar.dart';

/// Persistent, non-intrusive Kibo companion widget rendered across all five primary screens.
///
/// Positioned inside each screen's layout flow so it never obscures charts,
/// action buttons, or bottom navigation controls.
class KiboCompanionBanner extends ConsumerWidget {
  const KiboCompanionBanner({
    super.key,
    required this.screenContext,
    this.onOpenAiAssistant,
  });

  final KiboCompanionContext screenContext;
  final VoidCallback? onOpenAiAssistant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = theme.extension<CaloriThemeTokens>();
    final companionState = ref.watch(kiboCompanionProvider);
    final controller = ref.read(kiboCompanionProvider.notifier);

    return Container(
      key: ValueKey('kibo_companion_${screenContext.name}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tokens?.cardSurface ?? colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: tokens?.borderOutline ?? colorScheme.outline,
        ),
        boxShadow: [
          BoxShadow(
            color: tokens?.softShadow ?? Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              KiboCharacterSlot(
                animationState: companionState.animationState,
                expression: companionState.expression,
                size: 56,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.kiboName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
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
                            companionState.animationState.stateMachineKey
                                .toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: KiboCharacterColors.outfitForestGreen,
                              fontWeight: FontWeight.w700,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.kiboRoleBadge,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (companionState.isBubbleVisible) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: tokens?.mutedSurface ??
                              colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          companionState.localizedMessage(l10n),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurface,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (onOpenAiAssistant != null)
                    IconButton(
                      key: ValueKey('kibo_banner_chat_${screenContext.name}'),
                      tooltip: l10n.aiAssistantEntryAction,
                      onPressed: onOpenAiAssistant,
                      icon: Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 20,
                        color: colorScheme.primary,
                      ),
                    ),
                  TextButton.icon(
                    onPressed: controller.toggleExpanded,
                    icon: Icon(
                      companionState.isExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      size: 18,
                    ),
                    label: Text(
                      companionState.isExpanded
                          ? l10n.kiboCollapseAction
                          : l10n.kiboExpandAction,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (companionState.isExpanded) ...[
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final action in companionState.availableActions)
                  ChoiceChip(
                    label: Text(action.label),
                    selected: companionState.animationState ==
                        action.targetAnimationState,
                    onSelected: (_) => controller.triggerAction(action),
                  ),
                if (onOpenAiAssistant != null)
                  ActionChip(
                    avatar: Icon(
                      Icons.auto_awesome_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    label: Text(l10n.aiAssistantEntryAction),
                    onPressed: onOpenAiAssistant,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
