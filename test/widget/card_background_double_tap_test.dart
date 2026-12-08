import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_view_model.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/card_background_renderer.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/editable_canvas_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Contextual double-tap arbitration: double-tap on canvas text starts
/// inline editing (text layer is above the background); double-tap on the
/// photo resets crop + focal point.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late File imageFile;
  late ProviderContainer container;

  final matrix = List<double>.generate(
    16,
    (i) => i == 0 || i == 5 ? 2.0 : (i == 12 ? 10.0 : 0.0),
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const storage = FlutterSecureStorage();
    final prefService = PreferencesService(
      prefs: prefs,
      secureStorage: storage,
    );
    await getIt.reset();
    await configureDependencies();
    getIt.allowReassignment = true;
    getIt.registerLazySingleton<PreferencesService>(() => prefService);

    tempDir = await Directory.systemTemp.createTemp('oreamnos_focal_test');
    imageFile = File('${tempDir.path}/tiny.png');
    // 1x1 transparent PNG.
    await imageFile.writeAsBytes(
      base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8Xw8AAwMCAO+ip1sAAAAASUVORK5CYII=',
      ),
    );
    container = ProviderContainer();
  });

  tearDown(() async {
    container.dispose();
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  Future<void> pumpHarness(WidgetTester tester) async {
    final notifier = container.read(cardGeneratorViewModelProvider.notifier);
    notifier.setCropTransform(matrix);
    notifier.setFocalPoint(const Offset(0.2, 0.3));
    final state = container
        .read(cardGeneratorViewModelProvider)
        .copyWith(
          backgroundImage: imageFile,
          surfaceMode: SurfaceMode.duotone,
          extractedPalette: const [Colors.blue, Colors.purple],
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(child: CardBackgroundRenderer(state: state)),
                const Positioned(
                  left: 16,
                  top: 16,
                  child: SizedBox(
                    width: 200,
                    child: EditableCanvasText('Hello', fieldKey: 'headline'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> doubleTapAt(WidgetTester tester, Offset pos) async {
    final first = await tester.startGesture(pos);
    await first.up();
    await tester.pump(const Duration(milliseconds: 60));
    final second = await tester.startGesture(pos);
    await second.up();
    await tester.pumpAndSettle(const Duration(milliseconds: 50));
  }

  testWidgets('double-tap on photo resets crop and focal point', (
    tester,
  ) async {
    await pumpHarness(tester);

    expect(container.read(cardGeneratorViewModelProvider).cropMatrix, matrix);
    expect(
      container.read(cardGeneratorViewModelProvider).focalPoint,
      const Offset(0.2, 0.3),
    );

    await doubleTapAt(tester, const Offset(400, 300));

    final state = container.read(cardGeneratorViewModelProvider);
    expect(state.cropMatrix, isNull);
    expect(state.focalPoint, isNull);
    // No inline text editor was opened by the photo tap.
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('double-tap on canvas text edits text, crop untouched', (
    tester,
  ) async {
    await pumpHarness(tester);

    final textCenter = tester.getCenter(find.text('Hello'));
    await doubleTapAt(tester, textCenter);

    expect(find.byType(TextField), findsOneWidget);
    final state = container.read(cardGeneratorViewModelProvider);
    expect(state.cropMatrix, matrix);
    expect(state.focalPoint, const Offset(0.2, 0.3));
  });
}
