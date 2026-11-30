import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/features/shell/widgets/floating_nav_bar.dart';

Widget _app({
  required int selectedIndex,
  required ValueChanged<int> onSelected,
  required bool hasHandoff,
  EdgeInsets viewPadding = EdgeInsets.zero,
}) {
  return ProviderScope(
    child: MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(padding: viewPadding, viewPadding: viewPadding),
        child: Scaffold(
          body: const SizedBox.shrink(),
          bottomNavigationBar: FloatingNavBar(
            selectedIndex: selectedIndex,
            onDestinationSelected: onSelected,
            hasHandoff: hasHandoff,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('renders five labelled destinations and reports taps', (
    tester,
  ) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      _app(selectedIndex: 0, onSelected: tapped.add, hasHandoff: false),
    );
    for (final label in ['Generate', 'Cards', 'Publish', 'Usage', 'Settings']) {
      expect(find.text(label), findsOneWidget);
    }

    // The selected item carries the primaryContainer fill.
    final theme = Theme.of(tester.element(find.byType(FloatingNavBar)));
    final items = find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.byType(AnimatedContainer),
    );
    final selectedDecoration =
        tester.widget<AnimatedContainer>(items.first).decoration
            as BoxDecoration;
    expect(
      selectedDecoration.color,
      theme.colorScheme.primaryContainer.withValues(alpha: 0.9),
    );

    await tester.tap(find.text('Cards'));
    expect(tapped, [1]);
  });

  testWidgets('handoff badge appears only when there is a handoff', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(selectedIndex: 2, onSelected: (_) {}, hasHandoff: true),
    );
    expect(
      find.byWidgetPredicate((w) => w is Badge && w.isLabelVisible),
      findsOneWidget,
    );

    await tester.pumpWidget(
      _app(selectedIndex: 2, onSelected: (_) {}, hasHandoff: false),
    );
    expect(
      find.byWidgetPredicate((w) => w is Badge && w.isLabelVisible),
      findsNothing,
    );
  });

  testWidgets('floating card keeps clearance for the bottom safe area', (
    tester,
  ) async {
    const bottomInset = 34.0;
    await tester.pumpWidget(
      _app(
        selectedIndex: 0,
        onSelected: (_) {},
        hasHandoff: false,
        viewPadding: const EdgeInsets.only(bottom: bottomInset),
      ),
    );

    final barPadding = find.descendant(
      of: find.byType(FloatingNavBar),
      matching: find.byType(Padding),
    );
    expect(barPadding, findsWidgets);
    final padding =
        tester.widget<Padding>(barPadding.first).padding as EdgeInsets;
    expect(padding.bottom, bottomInset + AppSpacing.sm);
    expect(
      tester.getSize(find.byType(FloatingNavBar).first).height,
      lessThan(150),
    );
  });
}
