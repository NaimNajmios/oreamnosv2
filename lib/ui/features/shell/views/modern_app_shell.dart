import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/features/publish/view_models/publish_handoff_view_model.dart';
import 'package:oreamnos/ui/features/shell/widgets/floating_nav_bar.dart';

/// App shell with a floating navigation card (Generate, Cards, Publish,
/// Usage, Settings). The bar stays in `Scaffold.bottomNavigationBar` so its
/// height is reserved and tab content is never occluded.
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

    // NOTE: tab-switch motion lives in the per-tab CustomTransitionPage
    // (app_router.dart) — wrapping the shell `child` Navigator in an
    // AnimatedSwitcher double-mounts it and trips duplicate-GlobalKey
    // errors, so the shell itself stays a plain pass-through.
    return Scaffold(
      body: child,
      bottomNavigationBar: FloatingNavBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) => _onTabTapped(context, index),
        hasHandoff: hasHandoff,
      ),
    );
  }
}
