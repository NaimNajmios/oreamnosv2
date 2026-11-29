import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/ui/features/settings/views/settings_backup_parser.dart';

void main() {
  group('parseSettingsBackup', () {
    test('parses a valid backup into a typed preference map', () {
      final parsed = parseSettingsBackup(
        '{"theme_mode":"dark","reading_text_size":19.5,"fan_mode":true}',
      );

      expect(
        parsed,
        equals({
          'theme_mode': 'dark',
          'reading_text_size': 19.5,
          'fan_mode': true,
        }),
      );
    });

    test('ignores surrounding whitespace', () {
      expect(
        parseSettingsBackup('  \n {"tone_mode":"casual"} \n '),
        equals({'tone_mode': 'casual'}),
      );
    });

    test('rejects empty input', () {
      expect(() => parseSettingsBackup('   '), throwsFormatException);
    });

    test('rejects JSON that is not an object', () {
      expect(() => parseSettingsBackup('[1, 2, 3]'), throwsFormatException);
      expect(() => parseSettingsBackup('"a string"'), throwsFormatException);
      expect(() => parseSettingsBackup('42'), throwsFormatException);
    });

    test('rejects malformed JSON', () {
      expect(
        () => parseSettingsBackup('{oops'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
