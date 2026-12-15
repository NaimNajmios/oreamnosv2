import 'package:flutter/material.dart';
import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';

/// Serene pill chip with animated selected states and hairline borders.
/// Optional press-scale + long-press mirror the original `NeoChip` motion.
class AppChip extends StatefulWidget {
  const AppChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.icon,
    this.count,
    this.selectedColor,
    this.selectedTextColor,
    this.pressScale = true,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final IconData? icon;
  final int? count;
  final Color? selectedColor;
  final Color? selectedTextColor;

  /// 0.92 press-scale feedback (Android `NeoChip` parity). Disable where
  /// chips sit inside competing gesture arenas.
  final bool pressScale;

  /// Tighter horizontal padding/gap and a shrinkable (ellipsized) label,
  /// for rows that must stay on one line without scrolling.
  final bool compact;

  @override
  State<AppChip> createState() => _AppChipState();
}

class _AppChipState extends State<AppChip> {
  double _scale = 1.0;

  void _setScale(double v) {
    if (!widget.pressScale || widget.onTap == null) return;
    if (_scale != v) setState(() => _scale = v);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.onTap != null;

    final selectedFg =
        widget.selectedTextColor ??
        (widget.selectedColor != null
            ? theme.colorScheme.onPrimary
            : theme.colorScheme.onPrimaryContainer);

    final bg = widget.selected
        ? (widget.selectedColor ?? theme.colorScheme.primaryContainer)
        : theme.colorScheme.surface;

    final border = widget.selected
        ? (widget.selectedColor ?? selectedFg.withValues(alpha: 0.5))
        : theme.colorScheme.outline.withValues(alpha: enabled ? 1.0 : 0.45);

    final textCol = widget.selected
        ? selectedFg
        : theme.colorScheme.onSurface.withValues(alpha: enabled ? 1.0 : 0.45);

    return Semantics(
      container: true,
      button: enabled,
      selected: widget.selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap == null
              ? null
              : () {
                  Haptics.selectionClick();
                  widget.onTap?.call();
                },
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  Haptics.lightImpact();
                  widget.onLongPress?.call();
                },
          onHighlightChanged: (h) => _setScale(h ? 0.92 : 1.0),
          borderRadius: AppSpacing.borderRadiusXl,
          child: AnimatedScale(
            scale: _scale,
            duration: AppMotion.fast,
            curve: Curves.easeOut,
            child: AnimatedContainer(
              duration: AppMotion.fast,
              // Interactive chips meet the 44dp minimum touch target; the
              // visual pill stretches to fill it (padding alone measured
              // ~36dp — below iOS 44pt / Android 48dp guidance).
              constraints: widget.onTap != null
                  ? const BoxConstraints(minHeight: 44)
                  : null,
              alignment: Alignment.center,
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 10 : 14,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: AppSpacing.borderRadiusXl,
                border: Border.all(color: border, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: AppMotion.fast,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: widget.selected
                        ? Icon(
                            widget.icon ?? Icons.check_rounded,
                            key: const ValueKey('selected'),
                            size: 16,
                            color: textCol,
                          )
                        : widget.icon != null
                        ? Icon(
                            widget.icon,
                            key: const ValueKey('icon'),
                            size: 16,
                            color: textCol,
                          )
                        : const SizedBox.shrink(key: ValueKey('none')),
                  ),
                  if (widget.selected || widget.icon != null)
                    SizedBox(width: widget.compact ? 6 : 8),
                  if (widget.compact)
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: textCol,
                          fontWeight: widget.selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                    )
                  else
                    Text(
                      widget.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: textCol,
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  if (widget.count != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: textCol.withValues(alpha: 0.12),
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                      child: Text(
                        widget.count.toString(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: textCol,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
