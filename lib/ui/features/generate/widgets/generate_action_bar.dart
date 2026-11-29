import 'package:flutter/material.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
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
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.sm,
        AppSpacing.screenHorizontal,
        AppSpacing.sm,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: SizedBox(
            width: double.infinity,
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
