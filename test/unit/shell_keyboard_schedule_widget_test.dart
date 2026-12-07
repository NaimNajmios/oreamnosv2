import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/rate_limit_guard.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/services/next_post_slot.dart';
import 'package:oreamnos/ui/features/facebook/views/compose/facebook_schedule_sheet.dart';
import 'package:oreamnos/ui/features/shell/views/modern_app_shell.dart';
import 'package:oreamnos/ui/features/shell/widgets/floating_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ModernAppShell keyboard behaviour', () {
    double? capturedBottomPadding;

    // ModernAppShell watches publishHandoffProvider, whose build pulls in
    // GenerateViewModel (UsageService/RateLimitGuard via getIt).
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await getIt.reset();
      getIt.registerSingleton<PreferencesService>(
        PreferencesService(
          prefs: prefs,
          secureStorage: const FlutterSecureStorage(),
        ),
      );
      getIt.registerSingleton<UsageService>(UsageService(prefs));
      getIt.registerSingleton<LogService>(LogService(prefs));
      getIt.registerSingleton<RateLimitGuard>(RateLimitGuard(prefs));
    });

    Widget app({required bool keyboardOpen, Widget? page}) {
      final router = GoRouter(
        initialLocation: '/',
        routes: [
          ShellRoute(
            builder: (context, state, child) => ModernAppShell(child: child),
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) =>
                    page ??
                    Builder(
                      builder: (context) {
                        capturedBottomPadding = MediaQuery.paddingOf(context)
                            .bottom;
                        return const SizedBox.expand();
                      },
                    ),
              ),
            ],
          ),
        ],
      );
      return ProviderScope(
        child: MaterialApp.router(
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              viewInsets: EdgeInsets.fromLTRB(0, 0, 0, keyboardOpen ? 300 : 0),
            ),
            child: child!,
          ),
        ),
      );
    }

    testWidgets('nav visible and space reserved with keyboard closed', (
      tester,
    ) async {
      await tester.pumpWidget(app(keyboardOpen: false));
      await tester.pump();

      final nav = tester.widget<FloatingNavBar>(find.byType(FloatingNavBar));
      expect(nav, isNotNull);
      final bar = tester.widget<IgnorePointer>(
        find.byKey(const ValueKey('floating-nav-keyboard-mask')),
      );
      expect(bar.ignoring, isFalse);
      expect(capturedBottomPadding, greaterThan(0));
      final opacity = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('floating-nav-keyboard-opacity')),
      );
      expect(opacity.opacity, 1);
    });

    testWidgets('nav hidden and no reserve while the keyboard is open', (
      tester,
    ) async {
      await tester.pumpWidget(app(keyboardOpen: true));
      await tester.pump();

      final bar = tester.widget<IgnorePointer>(
        find.byKey(const ValueKey('floating-nav-keyboard-mask')),
      );
      expect(bar.ignoring, isTrue);
      final opacity = tester.widget<AnimatedOpacity>(
        find.byKey(const ValueKey('floating-nav-keyboard-opacity')),
      );
      expect(opacity.opacity, 0);
      // The shell hands the reserved space back to the tab content.
      expect(capturedBottomPadding, 0);
    });

    // Regression: ModernAppShell's Scaffold must NOT resize for the
    // keyboard itself — every tab has its own Scaffold that does. If both
    // layers resized, the inset would be subtracted twice and the tab body
    // would collapse to a thin strip (the rest showing shell background).
    testWidgets('inner Scaffold body shrinks once, not twice', (tester) async {
      await tester.pumpWidget(
        app(
          keyboardOpen: true,
          page: Scaffold(
            appBar: AppBar(toolbarHeight: 56),
            body: const Column(
              children: [
                Expanded(child: TextField(key: ValueKey('inner-field'))),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final logicalHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final field = find.byKey(const ValueKey('inner-field'));
      expect(field, findsOneWidget);
      final fieldSize = tester.getSize(field);
      // Screen − AppBar − keyboard (300), shrunk exactly once.
      expect(fieldSize.height, closeTo(logicalHeight - 56 - 300, 1));
      // The field's bottom edge sits exactly at the keyboard's top edge,
      // not halfway up the screen.
      final bottom = tester.getBottomLeft(field).dy;
      expect(bottom, closeTo(logicalHeight - 300, 1));
    });
  });

  group('FacebookScheduleSheet next slot', () {
    testWidgets('one-tap button selects the suggested slot', (tester) async {
      final slot = DateTime(2026, 12, 10, 15, 40);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FacebookScheduleSheet(
              initial: DateTime(2026, 12, 10, 9, 0),
              nextSlot: NextPostSlotResult(
                slot: slot,
                reason: '1 hour after your last scheduled post',
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('Schedule for'), findsOneWidget);
      expect(
        find.text('1 hour after your last scheduled post'),
        findsOneWidget,
      );
      // The time tile still shows the initial pick.
      expect(find.text('9:00 AM'), findsOneWidget);

      await tester.tap(find.textContaining('Schedule for'));
      await tester.pump();

      // Tapping the suggestion moves the sheet's selection to the slot.
      expect(find.text('3:40 PM'), findsOneWidget);
    });

    testWidgets('no next slot: button is absent', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FacebookScheduleSheet(initial: DateTime(2026, 12, 10, 9, 0)),
          ),
        ),
      );
      expect(find.textContaining('Schedule for'), findsNothing);
    });
  });
}
