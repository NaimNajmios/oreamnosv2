import 'package:flutter/material.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';
import 'package:oreamnos/ui/core/widgets/app_outlined_button.dart';

/// Sticky footer for the Result stage only. Compose actions (Generate / Retry /
/// Stop) live in the scroll body, directly under "AI & options", so nothing
/// floats above the navigation bar until there is a post to act on.
class GenerateActionBar extends StatelessWidget {
  const GenerateActionBar({
    super.key,
    required this.onNewEntry,
    required this.onPublish,
    required this.publishLabel,
  });

  final VoidCallback onNewEntry;
  final VoidCallback onPublish;
  final String publishLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.sm,
        AppSpacing.screenHorizontal,
        AppSpacing.xl,
      ),
      child: Center(
        child: ConstrainedBox(
          // Match the floating nav card's width and pill language so the two
          // read as deliberate stacked actions rather than a dark slab.
          constraints: const BoxConstraints(maxWidth: 480),
          child: AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            backgroundColor: theme.colorScheme.surfaceContainer.withValues(
              alpha: 0.94,
            ),
            borderRadius: AppSpacing.borderRadiusPill,
            boxShadow: AppSpacing.softShadow(
              theme.brightness == Brightness.dark,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 1,
                  child: AppOutlinedButton(
                    label: 'New Entry',
                    icon: Icons.add_rounded,
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: onNewEntry,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  flex: 2,
                  child: AppButton(
                    label: publishLabel,
                    icon: Icons.send_rounded,
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onPressed: onPublish,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
