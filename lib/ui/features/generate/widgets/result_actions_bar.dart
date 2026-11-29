import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/app_copy_button.dart';
import 'package:oreamnos/ui/core/widgets/fluid_edit_button.dart';

/// Pinned action bar for the Result stage. The old four icons lived inside the
/// output card, forcing a long scroll to reach them; they now stay visible.
class ResultActionsBar extends StatelessWidget {
  const ResultActionsBar({
    super.key,
    required this.isEditing,
    required this.onToggleEdit,
    required this.onCardStudio,
    required this.onReadingMode,
    required this.copyText,
  });

  final bool isEditing;
  final VoidCallback onToggleEdit;
  final VoidCallback onCardStudio;
  final VoidCallback onReadingMode;
  final String copyText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              FluidEditButton(isEditing: isEditing, onToggle: onToggleEdit),
              IconButton(
                icon: const Icon(Icons.image_outlined, size: 20),
                tooltip: 'Card Studio',
                onPressed: onCardStudio,
              ),
              IconButton(
                icon: const Icon(Icons.fullscreen_rounded, size: 22),
                tooltip: 'Reading Mode',
                onPressed: onReadingMode,
              ),
              AppCopyButton(textToCopy: copyText),
              IconButton(
                icon: const Icon(Icons.share_rounded, size: 20),
                tooltip: 'Share',
                onPressed: () {
                  Haptics.lightImpact();
                  // ignore: deprecated_member_use
                  Share.share(copyText);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
