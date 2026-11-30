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
          body: Stack(
            children: [
              const SizedBox.expand(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: FloatingNavBar(
                  selectedIndex: selectedIndex,
                  onDestinationSelected: onSelected,
                  hasHandoff: hasHandoff,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Finder _items() => find.descendant(
  of: find.byType(FloatingNavBar),
  matching: find.byType(AnimatedContainer),
);

void main() {
  testWidgets('renders five destinations and reports taps', (tester) async {
    final tapped = <int>[];
    await tester.pumpWidget(
      _app(selectedIndex: 0, onSelected: tapped.add, hasHandoff: false),
    );

    for (final label in ['Generate', 'Cards', 'Publish', 'Usage', 'Settings']) {
      expect(find.byTooltip(label), findsOneWidget);
    }
    // Only the selected destination shows its label.
    expect(find.text('Generate'), findsOneWidget);
    expect(find.text('Cards'), findsNothing);

    final theme = Theme.of(tester.element(find.byType(FloatingNavBar)));
    expect(_items().evaluate().length, 5);
    expect(tester.getSize(_items().at(0)).width, 116);
    final labelRect = tester.getRect(find.text('Generate'));
    final iconRect = tester.getRect(
      find.descendant(of: _items().at(0), matching: find.byType(Icon)).first,
    );
    expect(labelRect.left, greaterThan(iconRect.right));
    expect(tester.getSize(_items().at(1)).width, 52);
    final selectedDecoration =
        tester.widget<AnimatedContainer>(_items().at(0)).decoration
            as BoxDecoration;
    expect(
      selectedDecoration.color,
      theme.colorScheme.primaryContainer.withValues(alpha: 0.9),
    );

    await tester.tap(find.byTooltip('Cards'));
    expect(tapped, [1]);

    // Switching selection expands the new item and hides the old label.
    await tester.pumpWidget(
      _app(selectedIndex: 1, onSelected: tapped.add, hasHandoff: false),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cards'), findsOneWidget);
    expect(find.text('Generate'), findsNothing);
    expect(tester.getSize(_items().at(1)).width, 116);
    expect(tester.getSize(_items().at(0)).width, 52);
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
    expect(find.text('Publish'), findsOneWidget);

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
      FloatingNavBar.reservedHeight(bottomInset),
    );
  });
}
