import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/ui/features/card_generator/widgets/primitives/stat_bar.dart';

void main() {
  group('data-viz primitives', () {
    test('StatBar parses values with units', () {
      expect(StatBar.parse('62%'), 62);
      expect(StatBar.parse('1.5'), 1.5);
      expect(StatBar.parse('n/a'), 50);
    });
  });
}
