/// The Dart payload version and the native version gate live in two languages
/// in two files, so nothing else notices when one is bumped without the
/// other: `BaseOreamnosWidget.buildViews` then rejects every payload and
/// renders the "Open Oreamnos to update this widget" notice on every placed
/// widget until the next release.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:oreamnos/domain/models/home_widget_snapshot.dart';

const _baseWidget =
    'android/app/src/main/java/com/najmi/oreamnos/widget/BaseOreamnosWidget.java';

void main() {
  test('native PAYLOAD_VERSION matches Dart currentVersion', () {
    final source = File(_baseWidget).readAsStringSync();
    final gate = RegExp(r'PAYLOAD_VERSION\s*=\s*"([^"]+)"').firstMatch(source);

    expect(
      gate,
      isNotNull,
      reason: 'PAYLOAD_VERSION not found in $_baseWidget',
    );
    expect(
      gate!.group(1),
      HomeWidgetKeys.currentVersion,
      reason:
          'Bump BaseOreamnosWidget.PAYLOAD_VERSION and '
          'HomeWidgetKeys.currentVersion in the same commit, or every '
          'placed widget renders the outdated notice.',
    );
  });
}
