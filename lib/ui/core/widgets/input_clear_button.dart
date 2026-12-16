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
    this.compact = false,
  });

  final VoidCallback onClear;
  final String label;
  final String confirmLabel;
  final Duration timeout;

  /// When false the pill renders muted and ignores taps.
  final bool enabled;

  /// Tighter horizontal padding/gap and a shrinkable (ellipsized) label,
  /// for rows that must stay on one line without scrolling.
  final bool compact;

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

  Widget _label(String text, Color color, {required bool confirming}) {
    final style = Theme.of(context).textTheme.labelMedium?.copyWith(
      color: color,
      fontWeight: confirming ? FontWeight.w600 : FontWeight.w500,
    );
    // The wrapping Semantics already carries this label; excluding the
    // descendant text prevents screen readers announcing it twice.
    if (!widget.compact) {
      return ExcludeSemantics(child: Text(text, style: style));
    }
    return Flexible(
      child: ExcludeSemantics(
        child: Text(
          text,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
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
            // Interactive pills meet the 44dp minimum touch target,
            // mirroring AppChip (visual pill stretches to fill it).
            constraints: enabled ? const BoxConstraints(minHeight: 44) : null,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 10 : 14,
              vertical: 8,
            ),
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
                        SizedBox(width: widget.compact ? 6 : 8),
                        _label(
                          widget.confirmLabel,
                          foreground,
                          confirming: true,
                        ),
                      ],
                    )
                  : Row(
                      key: const ValueKey('idle'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.clear_rounded, size: 16, color: foreground),
                        SizedBox(width: widget.compact ? 6 : 8),
                        _label(widget.label, foreground, confirming: false),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
