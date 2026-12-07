import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/features/publish/view_models/publish_handoff_view_model.dart';
import 'package:oreamnos/ui/features/shell/widgets/floating_nav_bar.dart';

/// App shell with a truly floating navigation card (Generate, Cards,
/// Publish, Usage, Settings). The bar is drawn over the tab content in a
/// [Stack]; the tab subtree gets extra bottom MediaQuery padding so nothing
/// is hidden behind it and no empty background strip is reserved.
class ModernAppShell extends ConsumerWidget {
  const ModernAppShell({super.key, required this.child});

  final Widget child;

  int _currentIndex(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    if (location.startsWith(RoutePaths.settings)) return 4;
    if (location.startsWith(RoutePaths.usage)) return 3;
    if (location.startsWith(RoutePaths.publish)) return 2;
    if (location.startsWith(RoutePaths.cardGenerator)) return 1;
    return 0; // default to generate
  }

  void _onTabTapped(BuildContext context, int index) {
    Haptics.selectionClick();
    switch (index) {
      case 0:
        context.go(RoutePaths.generate);
      case 1:
        context.go(RoutePaths.cardGenerator);
      case 2:
        context.go(RoutePaths.publish);
      case 3:
        context.go(RoutePaths.usage);
      case 4:
        context.go(RoutePaths.settings);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = _currentIndex(context);
    final hasHandoff = ref.watch(publishHandoffProvider) != null;
    final media = MediaQuery.of(context);
    // While the keyboard is open the floating bar must get out of the way:
    // it would otherwise ride up over the keyboard, cover the focused
    // input, and the shell would keep reserving its height for nothing.
    final keyboardOpen = media.viewInsets.bottom > 0;
    final reserve = keyboardOpen
        ? 0.0
        : FloatingNavBar.reservedHeight(media.viewPadding.bottom);

    // NOTE: tab-switch motion lives in the per-tab CustomTransitionPage
    // (app_router.dart) — wrapping the shell `child` Navigator in an
    // AnimatedSwitcher double-mounts it and trips duplicate-GlobalKey
    // errors, so the shell itself stays a plain pass-through.
    // resizeToAvoidBottomInset stays OFF here: every shell tab builds its
    // own Scaffold (which resizes for the keyboard itself). If both layers
    // resized, the keyboard inset would be subtracted twice — the tab body
    // would collapse to a thin strip at the top with the shell's scaffold
    // background (near-black in dark themes) filling the rest of the screen.
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          MediaQuery(
            data: media.copyWith(
              padding: media.padding.copyWith(
                bottom: media.padding.bottom + reserve,
              ),
            ),
            child: child,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ExcludeSemantics(
              excluding: keyboardOpen,
              child: IgnorePointer(
                key: const ValueKey('floating-nav-keyboard-mask'),
                ignoring: keyboardOpen,
                child: AnimatedSlide(
                  offset: keyboardOpen ? const Offset(0, 1.5) : Offset.zero,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  child: AnimatedOpacity(
                    key: const ValueKey('floating-nav-keyboard-opacity'),
                    opacity: keyboardOpen ? 0 : 1,
                    duration: const Duration(milliseconds: 150),
                    curve: Curves.easeOutCubic,
                    child: FloatingNavBar(
                      selectedIndex: currentIndex,
                      onDestinationSelected: (index) =>
                          _onTabTapped(context, index),
                      hasHandoff: hasHandoff,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
