import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const List<_Destination> _destinations = [
  _Destination(
    'Generate',
    Icons.auto_awesome_outlined,
    Icons.auto_awesome_rounded,
  ),
  _Destination('Cards', Icons.palette_outlined, Icons.palette_rounded),
  _Destination('Publish', Icons.send_outlined, Icons.send_rounded),
  _Destination('Usage', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
  _Destination('Settings', Icons.tune_outlined, Icons.tune_rounded),
];

/// Floating navigation card for the five shell tabs. The shell draws this as
/// a true overlay in a [Stack], so tab content continues behind it; the shell
/// injects extra bottom MediaQuery padding so nothing is hidden.
///
/// Unselected destinations are icon-only; the active one expands to show its
/// label to the right of the icon. Semantics and tooltips stay on all five
/// items.
class FloatingNavBar extends ConsumerWidget {
  const FloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.hasHandoff,
  });

  static const double barHeight = 88;

  static double reservedHeight(double viewPaddingBottom) {
    final bottomPad =
        (viewPaddingBottom > AppSpacing.sm
            ? viewPaddingBottom
            : AppSpacing.sm) +
        AppSpacing.sm;
    return barHeight + AppSpacing.xs + bottomPad;
  }

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final bool hasHandoff;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final reduceMotion = AppMotion.shouldReduceMotion(context);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomPad =
        (bottomInset > AppSpacing.sm ? bottomInset : AppSpacing.sm) +
        AppSpacing.sm;

    return SizedBox(
      height: reservedHeight(bottomInset),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenHorizontal,
          AppSpacing.xs,
          AppSpacing.screenHorizontal,
          bottomPad,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: SizedBox(
              height: barHeight,
              child: AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                borderRadius: AppSpacing.borderRadiusPill,
                boxShadow: AppSpacing.softShadow(
                  theme.brightness == Brightness.dark,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _destinations.length; i++)
                      _item(context, i, theme, reduceMotion),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(
    BuildContext context,
    int index,
    ThemeData theme,
    bool reduceMotion,
  ) {
    final destination = _destinations[index];
    final selected = index == selectedIndex;
    final foreground = selected
        ? theme.colorScheme.primary
        : theme.colorScheme.onSurfaceVariant;
    final background = selected
        ? theme.colorScheme.primaryContainer.withValues(alpha: 0.9)
        : Colors.transparent;
    final duration = reduceMotion ? Duration.zero : AppMotion.fast;

    Widget icon = Icon(
      selected ? destination.selectedIcon : destination.icon,
      size: 20,
      color: foreground,
    );
    if (index == 2) {
      icon = Badge(isLabelVisible: hasHandoff, smallSize: 8, child: icon);
    }

    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      child: Tooltip(
        message: destination.label,
        child: InkWell(
          onTap: () => onDestinationSelected(index),
          borderRadius: AppSpacing.borderRadiusPill,
          child: AnimatedContainer(
            duration: duration,
            curve: Curves.easeOutCubic,
            width: selected ? 116 : 52,
            height: 56,
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppSpacing.borderRadiusPill,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 40, height: 40, child: Center(child: icon)),
                Flexible(
                  child: AnimatedSwitcher(
                    duration: duration,
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: SizeTransition(
                        sizeFactor: animation,
                        alignment: Alignment.centerLeft,
                        child: child,
                      ),
                    ),
                    child: selected
                        ? Text(
                            destination.label,
                            key: const ValueKey('nav-label'),
                            textAlign: TextAlign.left,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: foreground,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : const SizedBox.shrink(key: ValueKey('no-nav-label')),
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
