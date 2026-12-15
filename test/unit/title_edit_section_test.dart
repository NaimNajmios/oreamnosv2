import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/ui/core/widgets/curated_post_sections.dart';
import 'package:oreamnos/ui/features/generate/widgets/title_edit_section.dart';

void main() {
  group('TitleEditSection', () {
    String? savedTitle;
    TitleRewriteStyle? rewrittenStyle;

    Future<void> pumpSection(
      WidgetTester tester, {
      String title = 'Arsenal Beat Chelsea 2-0',
      String bodyMarkdown = 'Body text under the title.',
      bool isGenerating = false,
      String? rewriteNotice,
    }) async {
      savedTitle = null;
      rewrittenStyle = null;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TitleEditSection(
                    title: title,
                    bodyMarkdown: bodyMarkdown,
                    visible: true,
                    uppercase: false,
                    isGenerating: isGenerating,
                    rewriteNotice: rewriteNotice,
                    onSaveTitle: (value) => savedTitle = value,
                    onRewriteStyle: (style) async {
                      rewrittenStyle = style;
                    },
                  ),
                  const Text('Body text under the title.'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('shows TITLE header with separate edit/rewrite actions', (
      tester,
    ) async {
      await pumpSection(tester);

      expect(find.text('TITLE'), findsOneWidget);
      expect(find.byTooltip('Edit title'), findsOneWidget);
      expect(find.byTooltip('Rewrite title'), findsOneWidget);
      expect(find.text('Arsenal Beat Chelsea 2-0'), findsOneWidget);
      // Neither flow is open initially.
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Clickbait'), findsNothing);
    });

    testWidgets('pencil edits inline in place and saves trimmed title', (
      tester,
    ) async {
      await pumpSection(tester);

      await tester.tap(find.byTooltip('Edit title'));
      await tester.pump();

      expect(find.byType(TextField), findsOneWidget);
      // The body stays visible while editing.
      expect(find.text('Body text under the title.'), findsOneWidget);
      // No AI chips in the manual flow.
      expect(find.text('Clickbait'), findsNothing);

      await tester.enterText(find.byType(TextField), '  New Headline  ');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pump();

      expect(savedTitle, 'New Headline');
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('cancel discards the inline edit without saving', (
      tester,
    ) async {
      await pumpSection(tester);

      await tester.tap(find.byTooltip('Edit title'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'Unsaved draft');
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Cancel'));
      await tester.tap(find.text('Cancel'));
      await tester.pump();

      expect(savedTitle, isNull);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Arsenal Beat Chelsea 2-0'), findsOneWidget);
    });

    testWidgets('sparkles expands style chips only, tap rewrites', (
      tester,
    ) async {
      await pumpSection(tester);

      await tester.tap(find.byTooltip('Rewrite title'));
      await tester.pump();

      expect(find.text('Faithful'), findsOneWidget);
      expect(find.text('More engaging'), findsOneWidget);
      expect(find.text('Clickbait'), findsOneWidget);
      expect(find.text('Question hook'), findsOneWidget);
      // The manual flow is not present in the rewrite surface.
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Save'), findsNothing);

      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('Clickbait'));
      await tester.tap(find.text('Clickbait'));
      await tester.pump();
      await tester.pump();

      expect(rewrittenStyle, TitleRewriteStyle.clickbait);
      // Chips collapse after the tap.
      expect(find.text('Clickbait'), findsNothing);
    });

    testWidgets('shows inline fallback notice when provided', (tester) async {
      await pumpSection(
        tester,
        rewriteNotice: "Couldn't make a natural question hook title — kept the original title instead.",
      );

      expect(
        find.text(
          "Couldn't make a natural question hook title — kept the original title instead.",
        ),
        findsOneWidget,
      );
    });

    testWidgets('both actions disabled while generating', (tester) async {
      await pumpSection(tester, isGenerating: true);

      final edit = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.edit_outlined),
          matching: find.byType(IconButton),
        ),
      );
      final rewrite = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.auto_awesome_outlined),
          matching: find.byType(IconButton),
        ),
      );
      expect(edit.onPressed, isNull);
      expect(rewrite.onPressed, isNull);
    });

    testWidgets('rewrite disabled without body text, edit still works', (
      tester,
    ) async {
      await pumpSection(tester, bodyMarkdown: '   ');

      final edit = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.edit_outlined),
          matching: find.byType(IconButton),
        ),
      );
      final rewrite = tester.widget<IconButton>(
        find.ancestor(
          of: find.byIcon(Icons.auto_awesome_outlined),
          matching: find.byType(IconButton),
        ),
      );
      expect(edit.onPressed, isNotNull);
      expect(rewrite.onPressed, isNull);
    });

    testWidgets('plain TitleBlock (Reading Mode) shows no header/actions', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: TitleBlock(title: 'Reading Title')),
        ),
      );

      expect(find.text('Reading Title'), findsOneWidget);
      expect(find.text('TITLE'), findsNothing);
      expect(find.byTooltip('Edit title'), findsNothing);
      expect(find.byTooltip('Rewrite title'), findsNothing);
    });
  });
}
