import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/focal_pick_overlay.dart';

void main() {
  testWidgets('tap reports normalized position clamped to 0..1', (
    tester,
  ) async {
    final picks = <Offset>[];
    var cancels = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 200,
            height: 100,
            child: FocalPickOverlay(
              onPick: picks.add,
              onCancel: () => cancels++,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tap the photo to set the focal point'), findsOneWidget);

    final origin = tester.getTopLeft(find.byType(FocalPickOverlay));
    await tester.tapAt(origin + const Offset(50, 25));
    await tester.pumpAndSettle();
    expect(picks, [const Offset(0.25, 0.25)]);

    // Just inside the far corner (the exact corner is outside hit bounds).
    await tester.tapAt(origin + const Offset(199, 99));
    await tester.pumpAndSettle();
    expect(picks.last.dx, closeTo(0.995, 0.001));
    expect(picks.last.dy, closeTo(0.99, 0.001));

    await tester.tap(find.byKey(const ValueKey('focal-pick-cancel')));
    await tester.pumpAndSettle();
    expect(cancels, 1);
    // Cancel tap must not also register as a pick.
    expect(picks, hasLength(2));
  });
}
