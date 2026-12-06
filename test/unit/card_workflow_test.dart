import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_field_registry.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/card_workflow_config.dart';
import 'package:oreamnos/domain/services/card_content_refiner.dart';
import 'package:oreamnos/domain/services/card_template_classifier.dart';

CardBrief brief(String headline, String body, {String subtext = ''}) {
  return CardBrief(
    headline: headline,
    subtext: subtext,
    fullText: body,
    provider: AiProvider.gemini,
    modelId: 'test-model',
  );
}

void main() {
  group('CardTemplateClassifier heuristics', () {
    test('scoreline + full time → detailed scoreboard, confident', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief('JDT 2 - 1 Pahang', 'Full time di Stadium Sultan Ibrahim.'),
      );
      expect(result?.template, CardTemplate.detailedScoreboard);
      expect(
        result!.confidence,
        greaterThanOrEqualTo(CardTemplateClassifier.acceptThreshold),
      );
    });

    test('transfer fee → transfer news', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Berita perpindahan',
          'Bomangi bakal berpindah dengan yuran €40 juta.',
        ),
      );
      expect(result?.template, CardTemplate.transferNews);
    });

    test('signing announcement → signing (moment family)', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Kelab sahkan signing',
          'Pemain itu menandatangani kontrak dua tahun.',
        ),
      );
      expect(result?.template, CardTemplate.signing);
    });

    test('lineup + formation → starting XI', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief('Kesebelasan utama JDT', 'Formasi 4-3-3 untuk malam ini.'),
      );
      expect(result?.template, CardTemplate.startingXI);
    });

    test('ACL injury → injury report', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Squad update',
          'Pemain mengalami kecederaan ACL dan menjalani surgeri.',
        ),
      );
      expect(result?.template, CardTemplate.injuryReport);
    });

    test('birthday signal → birthday', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Hari jadi bintang KL',
          'Hari ini merupakan ulang tahun kelahirannya yang ke-30.',
        ),
      );
      expect(result?.template, CardTemplate.birthday);
    });

    test('quote attribution → headline quote', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Jurulatih yakin',
          '"Kami akan menang perlawanan ini esok malam," kata jurulatih itu dalam sidang media.',
        ),
      );
      expect(result?.template, CardTemplate.headlineQuote);
    });

    test('generic text without signals → null (caller falls back to AI)', () {
      final result = CardTemplateClassifier.classifyHeuristic(
        brief(
          'Berita sukan',
          'Sesuatu berlaku dalam dunia sukan tempatan semalam.',
        ),
      );
      expect(result, isNull);
    });
  });

  group('CardTemplateClassifier AI response parsing', () {
    test('parses fenced JSON with confidence', () {
      final result = CardTemplateClassifier.parseAiResponse(
        '```json\n{"template_intent":"goal","confidence":0.9}\n```',
      );
      expect(result?.template, CardTemplate.goal);
      expect(result?.confidence, 0.9);
    });

    test('parses JSON embedded in prose', () {
      final result = CardTemplateClassifier.parseAiResponse(
        'Keputusan: {"template_intent":"injury_report","confidence":0.7} selesai',
      );
      expect(result?.template, CardTemplate.injuryReport);
      expect(result?.confidence, 0.7);
    });

    test('unknown intent and freeform are rejected', () {
      expect(
        CardTemplateClassifier.parseAiResponse(
          '{"template_intent":"nonsense"}',
        ),
        isNull,
      );
      expect(
        CardTemplateClassifier.parseAiResponse(
          '{"template_intent":"freeform"}',
        ),
        isNull,
      );
    });

    test('literal social_post is accepted; confidence is clamped', () {
      final result = CardTemplateClassifier.parseAiResponse(
        '{"template":"social_post","confidence":7}',
      );
      expect(result?.template, CardTemplate.socialPost);
      expect(result?.confidence, 1.0);
    });
  });

  group('CardWorkflowConfig attempt ordering', () {
    test('defaults: heuristic classify, groq→gemini attempts, main-first extraction', () {
      const config = CardWorkflowConfig.defaults;
      expect(config.classifyMode, CardClassifyMode.heuristicFirst);
      expect(config.classifyAttempts(AiProvider.gemini), [
        AiProvider.groq,
        AiProvider.gemini,
      ]);
      expect(config.extractionAttempts(AiProvider.gemini), [AiProvider.gemini]);
      expect(config.refineMode, CardRefineMode.local);
    });

    test(
      'off classify has no attempts; attempts de-duplicate the main provider',
      () {
        const off = CardWorkflowConfig(classifyMode: CardClassifyMode.off);
        expect(off.classifyAttempts(AiProvider.groq), isEmpty);

        const mainOnly = CardWorkflowConfig(
          classifyMode: CardClassifyMode.mainProvider,
        );
        expect(mainOnly.classifyAttempts(AiProvider.cerebras), [
          AiProvider.cerebras,
        ]);
      },
    );

    test('cheap extraction order: classifier → fallback → main', () {
      const config = CardWorkflowConfig(
        extractionMode: CardExtractionMode.cheapFirst,
        classifierProvider: AiProvider.groq,
        fallbackProvider: AiProvider.openRouter,
      );
      expect(config.extractionAttempts(AiProvider.cerebras), [
        AiProvider.groq,
        AiProvider.openRouter,
        AiProvider.cerebras,
      ]);
    });
  });

  group('CardContentRefiner', () {
    test('strips markdown, links, URLs and hashtags', () {
      final cleaned = CardContentRefiner.cleanText(
        '**JDT** [menang](https://example.com) 2-1 di https://berita.my #JDT #LigaSuper',
      );
      expect(cleaned, isNot(contains('*')));
      expect(cleaned, isNot(contains('#')));
      expect(cleaned, isNot(contains('example.com')));
      expect(cleaned, contains('menang'));
    });

    test('fitToCap prefers a sentence boundary', () {
      const first = 'JDT mengesahkan kemenangan dramatik ke atas Pahang.';
      const text =
          '$first Ayat kedua yang sangat panjang dan tidak perlu dimuatkan '
          'dalam kad kerana melebihi had aksara yang dibenarkan untuk paparan.';
      final fitted = CardContentRefiner.fitToCap(text, 80);
      expect(fitted, first);
      expect(fitted.length, lessThanOrEqualTo(80));
    });

    test('fitToCap falls back to a word boundary with ellipsis', () {
      const text =
          'kata demi kata yang berterusan tanpa noktah sehingga melebihi '
          'had aksara dibenarkan untuk kad ini sekali lagi';
      final fitted = CardContentRefiner.fitToCap(text, 50);
      expect(fitted.length, lessThanOrEqualTo(51));
      expect(fitted.endsWith('…'), isTrue);
      expect(fitted.split(' ').last.endsWith('…'), isTrue);
    });

    test('refine fits fields to registry caps and cleans list values', () {
      const data = CardData.breakingNews(
        headline: '**TERKINI:** JDT menang besar #LigaSuper',
        subtext:
            'Kemenangan bergaya ini memastikan JDT kekal di puncak liga '
            'dengan kelebihan mata yang selesa ke atas pencabar terdekat '
            'mereka musim ini. [Baca lanjut](https://x.my) #JDT',
      );
      final refined = CardContentRefiner.refine(
        data,
        CardTemplate.breakingNews,
      );
      final subtextField = CardFieldRegistry.fieldsFor(
        CardTemplate.breakingNews,
      ).firstWhere((f) => f.key == 'subtext');
      final asBreaking = refined as BreakingNews;
      expect(asBreaking.headline, isNot(contains('#')));
      expect(asBreaking.headline, isNot(contains('*')));
      expect(
        asBreaking.subtext.length,
        lessThanOrEqualTo(subtextField.maxChars),
      );
      expect(asBreaking.subtext, isNot(contains('#')));
      expect(asBreaking.subtext, isNot(contains('x.my')));
    });
  });
}
