import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/services/local_ocr_model_manager.dart';

void main() {
  group('LocalOcrModelManager.parseLabels', () {
    test('appends the space class used by PaddleOCR CTCLabelDecode', () {
      const yaml = '''
Global:
  model_name: test
PostProcess:
  name: CTCLabelDecode
  character_dict:
  - 'A'
  - 'B'
  - 'C'
''';

      final labels = LocalOcrModelManager.parseLabels(yaml);

      expect(labels, ['A', 'B', 'C', ' ']);
    });

    test('does not duplicate an existing space class', () {
      const yaml = '''
PostProcess:
  character_dict:
  - 'A'
  - ' '
''';

      expect(LocalOcrModelManager.parseLabels(yaml), ['A', ' ']);
    });

    test('unquotes YAML scalars', () {
      const yaml = """
PostProcess:
  character_dict:
  - '!'
  - ''''
  - '-'
""";

      expect(LocalOcrModelManager.parseLabels(yaml), ['!', "'", '-', ' ']);
    });
  });
}
