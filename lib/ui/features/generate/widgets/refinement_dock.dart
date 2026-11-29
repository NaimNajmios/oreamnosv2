import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/domain/models/custom_pill.dart';
import 'package:oreamnos/domain/models/default_pill.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/refinement_pill.dart';

/// Refinement controls placed directly under the generated post, so the
/// "select pill → apply" loop stays in one thumb zone instead of sitting below
/// the entire result and the publish button.
class RefinementDock extends StatelessWidget {
  const RefinementDock({
    super.key,
    required this.customPills,
    required this.selectedIds,
    required this.isGenerating,
    required this.canUndo,
    required this.applyCount,
    required this.onTogglePill,
    required this.onAddCustomPill,
    required this.onEditCustomPill,
    required this.onUndo,
    required this.onRegenerateFromSource,
    required this.onApply,
  });

  final List<CustomPill> customPills;
  final Set<String> selectedIds;
  final bool isGenerating;
  final bool canUndo;
  final int applyCount;
  final void Function(String id) onTogglePill;
  final VoidCallback onAddCustomPill;
  final void Function(CustomPill pill) onEditCustomPill;
  final VoidCallback onUndo;
  final VoidCallback onRegenerateFromSource;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = AppMotion.shouldReduceMotion(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'Refine',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.primary,
              ),
            ),
            const Spacer(),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.sm,
              children: [
                if (canUndo)
                  TextButton(
                    onPressed: isGenerating ? null : onUndo,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      'Undo',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: isGenerating ? null : onRegenerateFromSource,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    'Regenerate from source',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final entry in kDefaultRefinementPills.asMap().entries)
                Padding(
                  padding: EdgeInsets.only(
                    left: entry.key == 0 ? 0 : AppSpacing.sm,
                  ),
                  child: _animated(
                    RefinementPill(
                      label: entry.value.label,
                      icon: entry.value.icon,
                      isSelected: selectedIds.contains(entry.value.id),
                      isDisabled: isGenerating,
                      onTap: () => onTogglePill(entry.value.id),
                    ),
                    entry.key,
                    reduceMotion,
                  ),
                ),
              for (final entry in customPills.asMap().entries)
                Padding(
                  padding: const EdgeInsets.only(left: AppSpacing.sm),
                  child: _animated(
                    RefinementPill(
                      label: entry.value.label,
                      isSelected: selectedIds.contains(entry.value.id),
                      isDisabled: isGenerating,
                      onTap: () => onTogglePill(entry.value.id),
                      onLongPress: () => onEditCustomPill(entry.value),
                    ),
                    kDefaultRefinementPills.length + entry.key,
                    reduceMotion,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(left: AppSpacing.sm),
                child: _animated(
                  RefinementPill(
                    label: 'Add Custom Pill',
                    icon: Icons.add_rounded,
                    isDisabled: isGenerating,
                    onTap: onAddCustomPill,
                  ),
                  kDefaultRefinementPills.length + customPills.length,
                  reduceMotion,
                ),
              ),
            ],
          ),
        ),
        if (applyCount > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label:
                  'Apply $applyCount refinement'
                  '${applyCount > 1 ? 's' : ''}',
              icon: Icons.auto_fix_high_rounded,
              height: 44,
              onPressed: isGenerating ? null : onApply,
            ),
          ),
        ],
      ],
    );
  }

  Widget _animated(Widget child, int index, bool reduceMotion) {
    if (reduceMotion) return child;
    return child
        .animate(delay: AppConstants.staggerDelay * index)
        .fadeIn(duration: const Duration(milliseconds: 180))
        .slideX(begin: -0.08, duration: const Duration(milliseconds: 180));
  }
}
