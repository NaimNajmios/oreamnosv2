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

/// Floating, rounded navigation card for the five shell tabs.
///
/// It stays in `Scaffold.bottomNavigationBar`, so Flutter reserves its height
/// and no tab content is hidden behind it. Labels remain plain [Text] widgets
/// so existing widget tests can still find and tap destinations by name.
class FloatingNavBar extends ConsumerWidget {
  const FloatingNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.hasHandoff,
  });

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

    // Give the shell an explicit height: Scaffold lays out bottomNavigationBar
    // with loose height constraints, and an unconstrained Padding/Center here
    // would otherwise expand to the full screen and collapse the tab body.
    return SizedBox(
      height: 88 + AppSpacing.xs + bottomPad,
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
              height: 88,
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
                  children: [
                    for (var i = 0; i < _destinations.length; i++)
                      Expanded(child: _item(context, i, theme, reduceMotion)),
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
            duration: reduceMotion ? Duration.zero : AppMotion.fast,
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            decoration: BoxDecoration(
              color: background,
              borderRadius: AppSpacing.borderRadiusPill,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(width: 40, height: 40, child: Center(child: icon)),
                const SizedBox(height: 2),
                SizedBox(
                  width: double.infinity,
                  child: Text(
                    destination.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: foreground,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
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
