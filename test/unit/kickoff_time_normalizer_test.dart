import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/services/kickoff_time_normalizer.dart';

void main() {
  // Fixed reference dates so British Summer Time resolution is deterministic.
  final winter = DateTime(2026, 1, 15);
  final summer = DateTime(2026, 7, 15);

  group('KickoffTimeNormalizer.normalizeForPrompt', () {
    test('converts an explicit GMT time to MYT', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off: 20:00 GMT.',
          referenceDate: winter,
        ),
        'Kick-off: 04:00 waktu Malaysia.',
      );
    });

    test('converts an explicit BST time with the +7 offset', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off: 20:00 BST.',
          referenceDate: summer,
        ),
        'Kick-off: 03:00 waktu Malaysia.',
      );
    });

    test('explicit GMT wins even when the reference date is in summer', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off: 20:00 GMT.',
          referenceDate: summer,
        ),
        'Kick-off: 04:00 waktu Malaysia.',
      );
    });

    test('converts 12-hour times and dot-separated minutes', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 7.45pm GMT.',
          referenceDate: winter,
        ),
        'Kick-off 03:45 waktu Malaysia.',
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 12:00am GMT.',
          referenceDate: winter,
        ),
        'Kick-off 08:00 waktu Malaysia.',
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 12:00pm GMT.',
          referenceDate: winter,
        ),
        'Kick-off 20:00 waktu Malaysia.',
      );
    });

    test('converts a bare time only for a known UK outlet', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 3pm at Anfield.',
          referenceDate: winter,
          sourceDomain: 'www.bbc.co.uk',
        ),
        'Kick-off 23:00 waktu Malaysia at Anfield.',
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 3pm at Anfield.',
          referenceDate: summer,
          sourceDomain: 'www.skysports.com',
        ),
        'Kick-off 22:00 waktu Malaysia at Anfield.',
      );
    });

    test('leaves a bare time alone without a UK source or cue', () {
      const input = 'The meeting starts at 20:00 in the office.';
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(input, referenceDate: winter),
        input,
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 3pm.',
          referenceDate: winter,
          sourceDomain: 'stadiumastro.com',
        ),
        'Kick-off 3pm.',
      );
    });

    test('leaves other zones untouched', () {
      for (final zone in ['CET', 'ET', 'PT', 'AEST']) {
        final input = 'Kick-off 20:00 $zone.';
        expect(
          KickoffTimeNormalizer.normalizeForPrompt(
            input,
            referenceDate: winter,
            sourceDomain: 'bbc.co.uk',
          ),
          input,
          reason: zone,
        );
      }
    });

    test('leaves already-converted MYT times untouched', () {
      const input = 'Perlawanan bermula 04:00 waktu Malaysia.';
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          input,
          referenceDate: winter,
          sourceDomain: 'bbc.co.uk',
        ),
        input,
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 04:00 MYT.',
          referenceDate: winter,
        ),
        'Kick-off 04:00 MYT.',
      );
    });

    test('is idempotent', () {
      final once = KickoffTimeNormalizer.normalizeForPrompt(
        'Kick-off: 20:00 GMT.',
        referenceDate: winter,
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(once, referenceDate: winter),
        once,
      );
    });

    test('shifts the weekday when the conversion crosses midnight', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Saturday 20:00 GMT.',
          referenceDate: winter,
        ),
        'Sunday 04:00 waktu Malaysia.',
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Sabtu 20:00 GMT.',
          referenceDate: winter,
        ),
        'Ahad 04:00 waktu Malaysia.',
      );
    });

    test('does not shift the weekday when the day is unchanged', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Saturday 15:00 GMT.',
          referenceDate: winter,
        ),
        'Saturday 23:00 waktu Malaysia.',
      );
    });

    test('shifts an explicit date when the conversion crosses midnight', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Saturday 5 January 2026, 20:00 GMT.',
          referenceDate: winter,
        ),
        'Sunday 6 January 2026, 04:00 waktu Malaysia.',
      );
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          '31 January 2026 20:00 GMT.',
          referenceDate: winter,
        ),
        '1 February 2026 04:00 waktu Malaysia.',
      );
    });

    test(
      'shifts numeric and ISO dates when the conversion crosses midnight',
      () {
        expect(
          KickoffTimeNormalizer.normalizeForPrompt(
            '05/01/2026 20:00 GMT.',
            referenceDate: winter,
          ),
          '06/01/2026 04:00 waktu Malaysia.',
        );
        expect(
          KickoffTimeNormalizer.normalizeForPrompt(
            '2026-01-05 20:00 GMT.',
            referenceDate: winter,
          ),
          '2026-01-06 04:00 waktu Malaysia.',
        );
        expect(
          KickoffTimeNormalizer.normalizeForPrompt(
            'Jan 5, 2026 20:00 GMT.',
            referenceDate: winter,
          ),
          'Jan 6, 2026 04:00 waktu Malaysia.',
        );
      },
    );

    test('does not shift a weekday that belongs to a different clause', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          "Saturday's 3-0 win was followed by a 20:00 GMT kick-off.",
          referenceDate: winter,
        ),
        "Saturday's 3-0 win was followed by a 04:00 waktu Malaysia kick-off.",
      );
    });

    test('does not convert a bare decimal even next to a kick-off cue', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Match stats: xG 1.50, kick-off 3pm.',
          referenceDate: winter,
          sourceDomain: 'bbc.co.uk',
        ),
        'Match stats: xG 1.50, kick-off 23:00 waktu Malaysia.',
      );
    });

    test('converts every time in a multi-time string', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          'Kick-off 20:00 GMT. Coverage 21:00 GMT.',
          referenceDate: winter,
        ),
        'Kick-off 04:00 waktu Malaysia. Coverage 05:00 waktu Malaysia.',
      );
    });

    test('preserves bullets, emoji and line breaks', () {
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          '⚽ 20:00 GMT\n📊 3-0\n• 90\' played',
          referenceDate: winter,
        ),
        '⚽ 04:00 waktu Malaysia\n📊 3-0\n• 90\' played',
      );
    });

    test('never touches scorelines, minutes, years, decimals or money', () {
      const input =
          'Liverpool 3-0 Man City. Goal at 45+2\'. Season 2024. xG 1.50. '
          'Passing 60%. Fee £20m.';
      expect(
        KickoffTimeNormalizer.normalizeForPrompt(
          input,
          referenceDate: winter,
          sourceDomain: 'bbc.co.uk',
        ),
        input,
      );
    });
  });

  group('KickoffTimeNormalizer.normalizeGeneratedText', () {
    test('fixes leftover explicit UK zones only', () {
      expect(
        KickoffTimeNormalizer.normalizeGeneratedText(
          'Perlawanan bermula 20:00 GMT.',
        ),
        'Perlawanan bermula 04:00 waktu Malaysia.',
      );
      expect(
        KickoffTimeNormalizer.normalizeGeneratedText(
          'Perlawanan bermula 20:00.',
        ),
        'Perlawanan bermula 20:00.',
      );
    });

    test('does not double-convert an MYT label', () {
      const input = 'Perlawanan bermula 04:00 waktu Malaysia.';
      expect(KickoffTimeNormalizer.normalizeGeneratedText(input), input);
    });
  });

  group('KickoffTimeNormalizer.normalizeCuratedPost', () {
    test('normalizes title and body', () {
      final post = CuratedPost(
        title: 'Kick-Off 20:00 GMT',
        bodyMarkdown: 'Perlawanan bermula 20:00 GMT di Anfield.',
        hashtags: const [],
        source: const SourceAttribution(label: 'BBC Sport'),
        rawMarkdown: '',
      );

      final result = KickoffTimeNormalizer.normalizeCuratedPost(post);
      expect(result.title, 'Kick-Off 04:00 waktu Malaysia');
      expect(
        result.bodyMarkdown,
        'Perlawanan bermula 04:00 waktu Malaysia di Anfield.',
      );
      expect(result.rawMarkdown, contains('waktu Malaysia'));
    });

    test('returns the same instance when nothing changes', () {
      final post = CuratedPost(
        title: 'Kick-Off 04:00 waktu Malaysia',
        bodyMarkdown: 'Tiada perubahan.',
        hashtags: const [],
        source: const SourceAttribution(label: 'BBC Sport'),
        rawMarkdown: '',
      );
      expect(
        identical(KickoffTimeNormalizer.normalizeCuratedPost(post), post),
        isTrue,
      );
    });
  });

  group('KickoffTimeNormalizer.containsUkTime', () {
    test('detects explicit UK zones only', () {
      expect(KickoffTimeNormalizer.containsUkTime('20:00 GMT'), isTrue);
      expect(KickoffTimeNormalizer.containsUkTime('20:00 BST'), isTrue);
      expect(KickoffTimeNormalizer.containsUkTime('20:00'), isFalse);
      expect(KickoffTimeNormalizer.containsUkTime('20:00 CET'), isFalse);
    });
  });
}
