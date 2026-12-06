import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_state.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_view_model.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/editable_canvas_text.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/fit_text.dart';

class _FakeCardGeneratorViewModel extends CardGeneratorViewModel {
  _FakeCardGeneratorViewModel();

  @override
  CardGeneratorState build() => const CardGeneratorState();
}

void main() {
  group('FitText', () {
    Future<void> pumpFit(
      WidgetTester tester,
      Widget child, {
      bool withScope = false,
    }) async {
      final app = MaterialApp(
        home: Scaffold(body: SizedBox(width: 120, child: child)),
      );
      await tester.pumpWidget(
        withScope
            ? ProviderScope(
                overrides: [
                  cardGeneratorViewModelProvider.overrideWith(
                    () => _FakeCardGeneratorViewModel(),
                  ),
                ],
                child: app,
              )
            : app,
      );
      await tester.pump();
    }

    testWidgets('short text keeps the design font size', (tester) async {
      await pumpFit(
        tester,
        const FitText('Short', style: TextStyle(fontSize: 20), maxLines: 1),
      );
      final text = tester.widget<Text>(find.byType(Text).first);
      expect(text.data, 'Short');
      expect(text.style!.fontSize, 20);
    });

    testWidgets('long text shrinks below the design size to fit', (
      tester,
    ) async {
      await pumpFit(
        tester,
        const FitText(
          'a very long piece of text that cannot fit on one line',
          style: TextStyle(fontSize: 20),
          maxLines: 1,
          minFontSize: 8,
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.byType(Text).first);
      expect(text.style!.fontSize, lessThan(20));
      expect(text.style!.fontSize, greaterThanOrEqualTo(8));
    });

    testWidgets('text that cannot fit at the floor ellipsizes at min size', (
      tester,
    ) async {
      await pumpFit(
        tester,
        const FitText(
          'a very long piece of text that cannot fit on one line at all',
          style: TextStyle(fontSize: 20),
          maxLines: 1,
          minFontSize: 18,
        ),
      );
      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.byType(Text).first);
      expect(text.style!.fontSize, 18);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('EditableCanvasText reports trimmed at the size floor', (
      tester,
    ) async {
      await pumpFit(
        tester,
        const EditableCanvasText(
          'a very long piece of text that cannot fit on one line at all',
          fieldKey: 'headline',
          style: TextStyle(fontSize: 20),
          maxLines: 1,
          minFontSize: 18,
        ),
        withScope: true,
      );
      await tester.pump();
      final element = tester.element(find.byType(EditableCanvasText));
      final container = ProviderScope.containerOf(element);
      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.trimmedFields, contains('headline'));
    });

    testWidgets('short EditableCanvasText does not report trimmed', (
      tester,
    ) async {
      await pumpFit(
        tester,
        const EditableCanvasText(
          'Short',
          fieldKey: 'headline',
          style: TextStyle(fontSize: 20),
          maxLines: 1,
          minFontSize: 18,
        ),
        withScope: true,
      );
      await tester.pump();
      final element = tester.element(find.byType(EditableCanvasText));
      final container = ProviderScope.containerOf(element);
      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.trimmedFields, isNot(contains('headline')));
    });

    testWidgets('with a fieldKey it delegates to EditableCanvasText', (
      tester,
    ) async {
      await pumpFit(
        tester,
        const FitText(
          'Editable value',
          fieldKey: 'headline',
          style: TextStyle(fontSize: 16),
          maxLines: 1,
        ),
        withScope: true,
      );
      expect(find.byType(EditableCanvasText), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
