import 'dart:async';

import 'package:flutter/material.dart';
import 'package:oreamnos/config/theme/app_colors.dart';
import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';

/// Pill-shaped clear action styled to sit alongside `AppChip` pills
/// (same padding, radius and typography).
///
/// Two-step by design: the first tap arms the button into its red
/// "Confirm?" state for [timeout]; a second tap clears. Callers pair this
/// with an Undo affordance (the Generate screen's clear shows an UNDO
/// snackbar) so an accidental confirm is still recoverable.
class InputClearButton extends StatefulWidget {
  const InputClearButton({
    super.key,
    required this.onClear,
    this.label = 'Clear',
    this.confirmLabel = 'Confirm?',
    this.timeout = const Duration(seconds: 3),
    this.enabled = true,
  });

  final VoidCallback onClear;
  final String label;
  final String confirmLabel;
  final Duration timeout;

  /// When false the pill renders muted and ignores taps.
  final bool enabled;

  @override
  State<InputClearButton> createState() => _InputClearButtonState();
}

class _InputClearButtonState extends State<InputClearButton>
    with SingleTickerProviderStateMixin {
  bool _isConfirming = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _handleClick() {
    if (!widget.enabled) return;
    if (!_isConfirming) {
      Haptics.selectionClick();
      setState(() => _isConfirming = true);
      _timer?.cancel();
      _timer = Timer(widget.timeout, () {
        if (mounted) setState(() => _isConfirming = false);
      });
    } else {
      _timer?.cancel();
      Haptics.mediumImpact();
      setState(() => _isConfirming = false);
      widget.onClear();
    }
  }

  void reset() {
    if (_isConfirming) {
      _timer?.cancel();
      setState(() => _isConfirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.enabled;
    final confirming = _isConfirming && enabled;

    final foreground = !enabled
        ? theme.colorScheme.onSurface.withValues(alpha: 0.45)
        : confirming
        ? AppColors.error
        : theme.colorScheme.onSurface;
    final background = confirming
        ? AppColors.error.withValues(alpha: 0.12)
        : theme.colorScheme.surface;
    final border = confirming
        ? AppColors.error.withValues(alpha: 0.5)
        : theme.colorScheme.outline.withValues(alpha: enabled ? 1.0 : 0.35);

    return Semantics(
      container: true,
      button: true,
      enabled: enabled,
      label: confirming ? widget.confirmLabel : widget.label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? _handleClick : null,
          borderRadius: AppSpacing.borderRadiusXl,
          child: AnimatedContainer(
            duration: AppMotion.fast,
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppSpacing.borderRadiusXl,
              border: Border.all(color: border, width: 1),
            ),
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: confirming
                  ? Row(
                      key: const ValueKey('confirming'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.warning_amber_rounded,
                          size: 16,
                          color: foreground,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          widget.confirmLabel,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    )
                  : Row(
                      key: const ValueKey('idle'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.clear_rounded, size: 16, color: foreground),
                        const SizedBox(width: 8),
                        Text(
                          widget.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: foreground,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
