import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/domain/services/title_rewrite_validator.dart';

const _body =
    'Arsenal beat Chelsea 2-0 at the Emirates on Saturday night. '
    'Saka scored twice for Arsenal.';

void main() {
  group('TitleRewriteValidator.parse', () {
    test('reads structured JSON title and style_applied', () {
      final parsed = TitleRewriteValidator.parse(
        '{"title":"  Adakah Arsenal menang 2-0? ","style_applied":true}',
      );
      expect(parsed.title, 'Adakah Arsenal menang 2-0?');
      expect(parsed.styleApplied, isTrue);
    });

    test('reads style_applied false and falls back to plain text', () {
      final declined = TitleRewriteValidator.parse(
        '```json\n{"title":"Arsenal menang 2-0","style_applied":false}\n```',
      );
      expect(declined.title, 'Arsenal menang 2-0');
      expect(declined.styleApplied, isFalse);

      final plain = TitleRewriteValidator.parse('  "Arsenal menang 2-0"  ');
      expect(plain.title, 'Arsenal menang 2-0');
      expect(plain.styleApplied, isTrue);
    });
  });

  group('TitleRewriteValidator.cleanTitle', () {
    test('strips labels, markdown and quotes, keeps one line', () {
      expect(
        TitleRewriteValidator.cleanTitle('Title:\n **Arsenal menang**  '),
        'Arsenal menang',
      );
      expect(
        TitleRewriteValidator.cleanTitle('Soalan: Adakah Arsenal menang?'),
        'Adakah Arsenal menang?',
      );
      expect(
        TitleRewriteValidator.cleanTitle('  "Big   Win\nTonight"  '),
        'Big Win Tonight',
      );
    });

    test('caps at 100 chars on a word boundary', () {
      final long = List.filled(30, 'word').join(' ');
      final cleaned = TitleRewriteValidator.cleanTitle(long);
      expect(cleaned.length, lessThanOrEqualTo(100));
      expect(cleaned.endsWith('word'), isTrue);
    });
  });

  group('TitleRewriteValidator.validate', () {
    test('accepts a grounded natural question', () {
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Adakah kemenangan 2-0 Arsenal cukup di Emirates?',
          body: _body,
        ),
        isNull,
      );
    });

    test('rejects questions that are not real grounded questions', () {
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Arsenal menang 2-0',
          body: _body,
        ),
        contains('question mark'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Arsenal menang 2-0?',
          body: _body,
        ),
        contains('interrogative'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Adakah anda tahu Arsenal menang 2-0?',
          body: _body,
        ),
        contains('anda'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Adakah pasukan itu menang 2-0?',
          body: _body,
        ),
        contains('name the team'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Adakah Arsenal menang 5-0?',
          body: _body,
        ),
        contains('not in the post content'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.question,
          title: 'Adakah Arsenal menang 2-0? Ya.',
          body: _body,
        ),
        contains('question mark'),
      );
    });

    test('accepts a concrete grounded clickbait hook', () {
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.clickbait,
          title: 'Arsenal 2-0 Chelsea: Apa maksud keputusan ini?',
          body: _body,
        ),
        isNull,
      );
    });

    test('rejects generic and ungrounded clickbait', () {
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.clickbait,
          title: 'Anda tidak akan percaya apa yang berlaku di Emirates',
          body: _body,
        ),
        contains('generic teaser'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.clickbait,
          title: 'Apa yang berlaku seterusnya?',
          body: _body,
        ),
        contains('generic teaser'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.clickbait,
          title: 'Satu keputusan mengejutkan malam ini',
          body: _body,
        ),
        contains('name the team'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.clickbait,
          title: 'Arsenal menang 4-0',
          body: _body,
        ),
        contains('not in the post content'),
      );
    });

    test('faithful and engaging reject invented numbers and empty titles', () {
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.engaging,
          title: 'Arsenal benam Chelsea 4-0',
          body: _body,
        ),
        contains('not in the post content'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.faithful,
          title: '   ',
          body: _body,
        ),
        contains('empty'),
      );
      expect(
        TitleRewriteValidator.validate(
          style: TitleRewriteStyle.engaging,
          title: 'Saka fires Arsenal past Chelsea',
          body: _body,
        ),
        isNull,
      );
    });
  });
}
