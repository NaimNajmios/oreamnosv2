import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/primitives/stat_bar.dart';

void main() {
  testWidgets('StatBar renders home/away split bar', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatBar(
            label: 'Possession',
            homeValue: '62%',
            awayValue: '38%',
            homeColor: Colors.blue,
            awayColor: Colors.red,
          ),
        ),
      ),
    );

    expect(find.text('62%'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });
}
