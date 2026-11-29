import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/domain/services/generation_prompt_manager.dart';
import 'package:oreamnos/domain/models/curated_post.dart';

void main() {
  group('GenerationPromptManager', () {
    test('buildSystemPrompt includes source when provided', () {
      final s = GenerationPromptManager.buildSystemPrompt(
        sourceUrl: 'https://example.com',
      );
      expect(s, contains('example.com'));
    });

    test('precomputed text analyses keep the prompt byte-identical', () {
      const text =
          '⚽ 2-0 at half time.\n• Pressing high\n• Counter attack\n'
          'A tactical shift in the second half with formation changes and '
          'positional rotations across the backline and midfield press.';
      final derived = GenerationPromptManager.buildSystemPrompt(
        sourceText: text,
        keepStructure: true,
      );
      final precomputed = GenerationPromptManager.buildSystemPrompt(
        sourceText: text,
        keepStructure: true,
        hasBullets: GenerationPromptManager.containsBulletPoints(text),
        isTechnical: GenerationPromptManager.isLongTechnicalContent(text),
      );
      expect(precomputed, derived);
    });

    test('precomputed user prompt text is byte-identical', () {
      const content = 'INPUT marker <<<SOURCE_INPUT>>> inside text';
      expect(
        GenerationPromptManager.buildUserPrompt(
          content,
          precomputedText: content,
        ),
        GenerationPromptManager.buildUserPrompt(content),
      );
    });

    test('schema builders cache identical immutable-by-contract maps', () {
      final a = GenerationPromptManager.jsonSchema(
        keepStructure: true,
        convertTimes: false,
      );
      final b = GenerationPromptManager.jsonSchema(
        keepStructure: true,
        convertTimes: false,
      );
      expect(identical(a, b), isTrue);
      expect(
        a['properties']['body']['description'],
        isNot(contains('waktu Malaysia')),
      );

      final gemini = GenerationPromptManager.geminiResponseSchema(
        keepStructure: true,
      );
      expect(
        identical(
          gemini,
          GenerationPromptManager.geminiResponseSchema(keepStructure: true),
        ),
        isTrue,
      );
      expect(gemini.containsKey('additionalProperties'), isFalse);
    });
    test('buildSystemPrompt without source has no source line', () {
      final s = GenerationPromptManager.buildSystemPrompt();
      expect(s, contains('If no URL is provided'));
      expect(s, isNot(contains('Input source URL is:')));
    });

    test('buildSystemPrompt adds Fan Mode instruction when enabled', () {
      final s1 = GenerationPromptManager.buildSystemPrompt(
        isFanModeEnabled: true,
        fanClubName: 'Arsenal',
      );
      expect(s1, contains('Act as a fan page representing Arsenal'));
      expect(s1, isNot(contains('neutral, unbiased')));

      final s2 = GenerationPromptManager.buildSystemPrompt(
        isFanModeEnabled: true,
      );
      expect(s2, contains('Act as a fan page representing the club mentioned'));
    });

    test('buildSystemPrompt adds Keep Structure instruction when enabled', () {
      final s = GenerationPromptManager.buildSystemPrompt(keepStructure: true);
      expect(s, contains('Mirror the source skeleton exactly'));
      expect(s, contains('Do NOT translate word-for-word'));
      expect(s, contains('Memang kelas tersendiri'));
      expect(s, isNot(contains('Translate line-by-line')));
    });

    test('keepStructure schema describes tight bullet lists', () {
      final keep = GenerationPromptManager.jsonSchema(keepStructure: true);
      final normal = GenerationPromptManager.jsonSchema();
      final keepBody =
          ((keep['properties'] as Map)['body'] as Map)['description'] as String;
      final normalBody =
          ((normal['properties'] as Map)['body'] as Map)['description']
              as String;
      expect(keepBody, contains('single \\n'));
      expect(keepBody, contains('never word-for-word'));
      expect(normalBody, contains('proportional to source'));
    });

    test('buildUserPrompt handles string', () {
      final p = GenerationPromptManager.buildUserPrompt('Hello news');
      expect(p, contains('Hello news'));
    });
    test('buildUserPrompt handles ExtractedArticle', () {
      const article = ExtractedArticle(
        text: 'Article text',
        url: 'https://ex.com',
        domain: 'ex.com',
      );
      final p = GenerationPromptManager.buildUserPrompt(article);
      expect(p, contains('Article text'));
    });

    test('geminiResponseSchema strips additionalProperties recursively', () {
      final schema = GenerationPromptManager.geminiResponseSchema();
      bool hasAdditional(dynamic node) {
        if (node is Map) {
          if (node.containsKey('additionalProperties')) return true;
          return node.values.any(hasAdditional);
        }
        if (node is List) return node.any(hasAdditional);
        return false;
      }

      expect(hasAdditional(schema), isFalse);
      // Structure retained for Gemini structured output.
      expect(schema['type'], 'object');
      final props = schema['properties'] as Map;
      expect(props.keys, containsAll(['title', 'body', 'source']));
      expect(schema['required'], containsAll(['title', 'body', 'source']));
      final source = props['source'] as Map;
      expect((source['properties'] as Map).keys, containsAll(['label', 'url']));
    });

    test('jsonSchema keeps additionalProperties for OpenAI strict mode', () {
      final schema = GenerationPromptManager.jsonSchema();
      expect(schema['additionalProperties'], isFalse);
    });

    test(
      'containsBulletPoints recognizes emoji and unicode bullet markers',
      () {
        expect(
          GenerationPromptManager.containsBulletPoints(
            '⚽ 12 goals\n⚽ 5 assists',
          ),
          isTrue,
        );
        expect(
          GenerationPromptManager.containsBulletPoints(
            '📊 85% pass accuracy\n📊 3 key passes',
          ),
          isTrue,
        );
        expect(
          GenerationPromptManager.containsBulletPoints(
            '▪ Matchday 1\n▪ Matchday 2',
          ),
          isTrue,
        );
        expect(
          GenerationPromptManager.containsBulletPoints(
            '▶ First half\n▶ Second half',
          ),
          isTrue,
        );
        expect(
          GenerationPromptManager.containsBulletPoints(
            '✓ Passed medical\n✓ Signed 5-year deal',
          ),
          isTrue,
        );
        expect(
          GenerationPromptManager.containsBulletPoints(
            'Just a regular narrative sentence without bullets.',
          ),
          isFalse,
        );
      },
    );

    test('buildSystemPrompt includes strict editorial guidelines against banal commentary', () {
      final s = GenerationPromptManager.buildSystemPrompt(keepStructure: true);
      expect(s, contains('STRICT EDITORIAL GUIDELINES:'));
      expect(
        s,
        contains('BANAL COMMENTARY & TRIVIAL VERDICTS ARE STRICTLY FORBIDDEN'),
      );
      expect(s, contains('PRESERVE structural emojis'));
    });

    test('buildSystemPrompt includes the UK -> MYT timezone contract', () {
      final s = GenerationPromptManager.buildSystemPrompt();
      expect(s, contains('TIMEZONE:'));
      expect(s, contains('waktu Malaysia'));
      expect(s, contains('GMT -> MYT: add 8 hours'));
      expect(s, contains('BST'));
      expect(s, contains('NEXT day in Malaysia'));
      expect(s, contains('CET'));
    });

    test('keepStructure prompt keeps the timezone exception', () {
      final s = GenerationPromptManager.buildSystemPrompt(keepStructure: true);
      expect(s, contains('TIMEZONE EXCEPTION'));
      expect(s, contains('Clock times are the ONE numeric field'));
    });

    test('convertTimes false removes the timezone contract', () {
      final s = GenerationPromptManager.buildSystemPrompt(convertTimes: false);
      expect(s, isNot(contains('TIMEZONE:')));
      expect(s, isNot(contains('waktu Malaysia')));

      final keep = GenerationPromptManager.buildSystemPrompt(
        keepStructure: true,
        convertTimes: false,
      );
      expect(keep, isNot(contains('TIMEZONE EXCEPTION')));

      final schema = GenerationPromptManager.jsonSchema(convertTimes: false);
      final body = schema['properties']['body']['description'] as String;
      expect(body, isNot(contains('waktu Malaysia')));
    });

    test('refinement prompt protects already-converted MYT times', () {
      final p = GenerationPromptManager.buildRefinementPrompt(
        originalPost: 'Perlawanan bermula 04:00 waktu Malaysia.',
        refinements: const ['rephrase'],
        includeSource: false,
      );
      expect(p, contains('never revert them to UK time'));
      expect(p, contains('waktu Malaysia'));
    });

    test('refinement prompt omits timezone rules when conversion is off', () {
      final p = GenerationPromptManager.buildRefinementPrompt(
        originalPost: 'Perlawanan bermula 20:00 GMT.',
        refinements: const ['rephrase'],
        includeSource: false,
        convertTimes: false,
      );
      expect(p, isNot(contains('TIMEZONE:')));
      expect(p, isNot(contains('waktu Malaysia')));
    });

    group('squeezeTextForGemini', () {
      test('collapses 3+ newlines to one blank line', () {
        expect(
          GenerationPromptManager.squeezeTextForGemini('a\n\n\n\n\nb'),
          'a\n\nb',
        );
      });
      test('trims trailing spaces on lines', () {
        expect(
          GenerationPromptManager.squeezeTextForGemini('a   \nb\t\t'),
          'a\nb',
        );
      });
      test('collapses horizontal runs to a single space', () {
        expect(
          GenerationPromptManager.squeezeTextForGemini('a   b\t\t\tc'),
          'a b c',
        );
      });
      test('never removes facts: single newlines are kept', () {
        final source = 'First line\nSecond line';
        expect(GenerationPromptManager.squeezeTextForGemini(source), source);
      });
    });

    group('squeezeForGemini', () {
      test('squeezes String payloads', () {
        expect(
          GenerationPromptManager.squeezeForGemini('a\n\n\n\n\nb'),
          'a\n\nb',
        );
      });
      test('squeezes ExtractedArticle text and keeps the payload shape', () {
        const article = ExtractedArticle(
          text: 'Alpha\n\n\n\n\nBeta',
          url: 'https://example.com/story',
          domain: 'example.com',
        );
        final squeezed = GenerationPromptManager.squeezeForGemini(article);
        expect(squeezed, isA<ExtractedArticle>());
        expect(squeezed.text, 'Alpha\n\nBeta');
        expect(squeezed.url, 'https://example.com/story');
      });
      test('passes through other payloads unchanged', () {
        expect(GenerationPromptManager.squeezeForGemini(42), 42);
        expect(GenerationPromptManager.squeezeForGemini(null), isNull);
      });
    });

    group('squeezeTextForPrompt', () {
      test('bounds long articles and preserves the length instruction', () {
        final long =
            '${'Match analysis. ' * 3000}\n\nLENGTH REQUIREMENT: 1200 chars';
        final squeezed = GenerationPromptManager.squeezeTextForPrompt(long);
        expect(
          squeezed.length,
          lessThanOrEqualTo(AppConstants.maxSourceTextChars),
        );
        expect(squeezed, endsWith('LENGTH REQUIREMENT: 1200 chars'));
      });
      test('leaves short text unchanged apart from whitespace', () {
        expect(
          GenerationPromptManager.squeezeTextForPrompt(
            'Short   text\n\n\nnext',
          ),
          'Short text\n\nnext',
        );
      });
    });
  });
}
