import 'package:flutter/material.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_outlined_button.dart';
import 'package:oreamnos/ui/core/widgets/kickoff_loading_indicator.dart';

enum GenerateActionBarMode { compose, busy, retry, result }

/// Sticky footer for both Generate stages. It owns the single primary action:
/// Generate (Compose), progress + Stop (busy), Retry (error), or the
/// New Entry / Review & publish pair (Result). Keeping these in one place
/// removes the old duplicate CTAs and makes Stop reachable without scrolling.
class GenerateActionBar extends StatelessWidget {
  const GenerateActionBar._({
    super.key,
    required this.mode,
    this.label = '',
    this.onPressed,
    this.onStop,
    this.onSecondary,
    this.enabled = true,
  });

  factory GenerateActionBar.compose({
    Key? key,
    required bool enabled,
    required VoidCallback? onGenerate,
  }) {
    return GenerateActionBar._(
      key: key,
      mode: GenerateActionBarMode.compose,
      label: 'Generate Post',
      enabled: enabled,
      onPressed: onGenerate,
    );
  }

  factory GenerateActionBar.busy({
    Key? key,
    required String label,
    required VoidCallback onStop,
  }) {
    return GenerateActionBar._(
      key: key,
      mode: GenerateActionBarMode.busy,
      label: label,
      onStop: onStop,
    );
  }

  factory GenerateActionBar.retry({Key? key, required VoidCallback onRetry}) {
    return GenerateActionBar._(
      key: key,
      mode: GenerateActionBarMode.retry,
      label: 'Retry generation',
      onPressed: onRetry,
    );
  }

  factory GenerateActionBar.result({
    Key? key,
    required VoidCallback onNewEntry,
    required VoidCallback onPublish,
    required String publishLabel,
  }) {
    return GenerateActionBar._(
      key: key,
      mode: GenerateActionBarMode.result,
      onPressed: onPublish,
      onSecondary: onNewEntry,
      label: publishLabel,
    );
  }

  final GenerateActionBarMode mode;
  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onStop;
  final VoidCallback? onSecondary;
  final bool enabled;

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
          child: SizedBox(width: double.infinity, child: _content(theme)),
        ),
      ),
    );
  }

  Widget _content(ThemeData theme) {
    switch (mode) {
      case GenerateActionBarMode.busy:
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: KickoffLoadingIndicator(
                    size: 14,
                    foregroundColor: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppOutlinedButton(
              label: 'Stop',
              icon: Icons.stop_circle,
              height: 44,
              onPressed: onStop,
            ),
          ],
        );

      case GenerateActionBarMode.result:
        return Row(
          children: [
            Expanded(
              flex: 1,
              child: AppOutlinedButton(
                label: 'New Entry',
                icon: Icons.add_rounded,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onPressed: onSecondary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              flex: 2,
              child: AppButton(
                label: label,
                icon: Icons.send_rounded,
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                onPressed: onPressed,
              ),
            ),
          ],
        );

      case GenerateActionBarMode.compose:
      case GenerateActionBarMode.retry:
        return AppButton(
          label: label,
          icon: mode == GenerateActionBarMode.retry
              ? Icons.refresh_rounded
              : Icons.auto_awesome_rounded,
          onPressed: enabled ? onPressed : null,
        );
    }
  }
}
