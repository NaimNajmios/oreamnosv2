import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/services/card_prompt_manager.dart';

void main() {
  group('CardPromptManager', () {
    test('systemPrompt contains empty string handling and template_intent', () {
      final s = CardPromptManager.buildSystemPrompt();
      expect(s, contains('empty string'));
      expect(s, contains('template_intent'));
      expect(s, contains('sentence case'));
    });

    test('systemPrompt contains the MYT timezone rule', () {
      final s = CardPromptManager.buildSystemPrompt();
      expect(s, contains('RULE 6'));
      expect(s, contains('waktu Malaysia'));
      expect(s, contains('GMT +8 hours'));
      expect(s, contains('BST +7 hours'));
    });
    test('buildPrompt for each template contains intent', () {
      for (final t in CardTemplate.all) {
        final p = CardPromptManager.buildPrompt(t, 'Test input', false);
        expect(p, contains(t.templateIntent), reason: 'missing for ${t.name}');
        expect(p, contains('INPUT'));
      }
    });
    test('buildPrompt isRefresh adds timestamp', () {
      final a = CardPromptManager.buildPrompt(
        CardTemplate.breakingNews,
        'hello',
        false,
      );
      final b = CardPromptManager.buildPrompt(
        CardTemplate.breakingNews,
        'hello',
        true,
      );
      expect(b.length, greaterThan(a.length));
      expect(b, contains('Refresh'));
    });
    test('buildUserPrompt defaults to breakingNews', () {
      final p = CardPromptManager.buildUserPromptForTemplate(
        null,
        'Hello world',
      );
      expect(p, contains('breaking_news'));
    });
  });
}
