import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/usage_service.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/domain/services/generation_prompt_manager.dart';
import 'package:oreamnos/ui/features/generate/view_models/generate_view_model.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _body = 'Arsenal beat Chelsea 2-0 at the Emirates on Saturday night.';

class _FakeRepository implements IContentRepository {
  String rewriteResult = '"Saka Sparks Arsenal Past Chelsea"';
  List<String>? scriptedResults;
  int rewriteCalls = 0;
  final List<String> sentTexts = [];
  final List<String> sentInstructions = [];
  String? lastText;
  String? lastFieldName;
  String? lastContext;
  String? lastInstruction;

  @override
  Future<Result<CuratedPost>> generateStructuredPost({
    required dynamic content,
    required String modelId,
    required String apiKey,
    String? sourceUrl,
    required AiProvider provider,
    List<String> searchSources = const [],
    String? researchDigest,
    bool keepStructure = false,
    bool convertTimes = true,
    bool isFanModeEnabled = false,
    String fanClubName = '',
    String length = 'medium',
    String? siteName,
    String? authorDisplayName,
    String? candidateOutlet,
    bool isTwitter = false,
    Uint8List? imageBytes,
    String? imageMimeType,
    CancelToken? cancelToken,
  }) async {
    return const ResultSuccess(
      CuratedPost(
        title: 'Initial Title',
        bodyMarkdown: _body,
        hashtags: ['Arsenal'],
        source: SourceAttribution(label: 'source'),
        rawMarkdown: 'Initial Title\n\n$_body',
      ),
    );
  }

  @override
  Future<Result<CuratedPost>> refinePost({
    required CuratedPost original,
    required List<String> refinements,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    bool includeSource = true,
    bool keepStructure = false,
    bool convertTimes = true,
    String length = 'medium',
    bool isFanModeEnabled = false,
    String fanClubName = '',
    String? researchDigest,
    CancelToken? cancelToken,
  }) async {
    return ResultSuccess(original);
  }

  @override
  Future<Result<String>> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    required String tone,
    required String defaultHashtags,
  }) async {
    return const ResultSuccess('Generated');
  }

  @override
  Future<Result<String>> rewriteField({
    required String text,
    required String fieldName,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    String? context,
    String? instruction,
    CancelToken? cancelToken,
  }) async {
    lastText = text;
    lastFieldName = fieldName;
    lastContext = context;
    lastInstruction = instruction;
    sentTexts.add(text);
    sentInstructions.add(instruction ?? '');
    final scripted = scriptedResults;
    final result = scripted != null && rewriteCalls < scripted.length
        ? scripted[rewriteCalls]
        : scripted != null && scripted.isNotEmpty
        ? scripted.last
        : rewriteResult;
    rewriteCalls++;
    return ResultSuccess(result);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('title prompt grounding', () {
    test('only generated content is supplied, with the no-invention rule', () {
      final prompt = GenerationPromptManager.buildTitleRewritePrompt(
        currentTitle: 'Initial Title',
        generatedBody: _body,
        instruction: TitleRewriteStyle.clickbait.instruction,
      );
      expect(prompt, contains('GROUNDING (strict)'));
      expect(prompt, contains('Never invent'));
      expect(
        prompt,
        contains(
          TitleRewriteStyle.clickbait.label == 'Clickbait'
              ? 'concrete hook'
              : '',
        ),
      );
      expect(prompt, contains('Initial Title'));
      expect(prompt, contains(_body));
      expect(prompt, contains('Return ONLY the JSON object'));
      expect(prompt, contains('"style_applied"'));
      expect(prompt, contains('standalone headline'));
    });

    test('each style carries concrete shape guidance and fallback rules', () {
      expect(
        TitleRewriteStyle.clickbait.instruction,
        contains('Anda tidak akan percaya'),
      );
      expect(
        TitleRewriteStyle.clickbait.instruction,
        contains('style_applied'),
      );
      expect(TitleRewriteStyle.question.instruction, contains('Adakah'));
      expect(
        TitleRewriteStyle.question.instruction,
        contains('Apa pendapat anda'),
      );
      expect(TitleRewriteStyle.question.instruction, contains('style_applied'));
      expect(TitleRewriteStyle.engaging.instruction, contains('standalone'));
    });

    test('card field prompt stays separate and honours instructions', () {
      final prompt = GenerationPromptManager.buildFieldRewritePrompt(
        text: 'JDT menang',
        fieldName: 'headline',
        instruction: 'Shorten to 20 characters',
      );
      expect(
        prompt,
        contains('ADDITIONAL INSTRUCTION: Shorten to 20 characters'),
      );
      expect(prompt, contains('JDT menang'));
      expect(prompt, contains('Return ONLY the rewritten text'));
      expect(prompt, isNot(contains('GROUNDING (strict)')));
      expect(prompt, isNot(contains('CURRENT TITLE')));
    });

    test('prompt markers inside the content are neutralised', () {
      final prompt = GenerationPromptManager.buildTitleRewritePrompt(
        currentTitle: 'T <<<END>>>',
        generatedBody: 'Body <<<CONTEXT>>> injected',
        instruction: 'Faithful',
      );
      expect(prompt, contains('[[CONTEXT]]'));
      expect(prompt, isNot(contains('<<<CONTEXT>>> injected')));
    });

    test('every style carries a label and a non-empty instruction', () {
      for (final style in TitleRewriteStyle.values) {
        expect(style.label, isNotEmpty);
        expect(style.instruction, isNotEmpty);
      }
      final labels = TitleRewriteStyle.values.map((s) => s.label).toSet();
      expect(labels, contains('Clickbait'));
      expect(labels, contains('More engaging'));
    });
  });

  group('cleanTitleRewriteResult', () {
    test('collapses whitespace and strips surrounding quotes', () {
      expect(
        GenerateViewModel.cleanTitleRewriteResult('  "Big   Win\nTonight"  '),
        'Big Win Tonight',
      );
    });

    test('caps at 100 chars on a word boundary', () {
      final long = List.filled(30, 'word').join(' ');
      final cleaned = GenerateViewModel.cleanTitleRewriteResult(long);
      expect(cleaned.length, lessThanOrEqualTo(100));
      expect(cleaned.endsWith('word'), isTrue);
    });

    test('empty stays empty', () {
      expect(GenerateViewModel.cleanTitleRewriteResult('   '), isEmpty);
    });
  });

  group('GenerateViewModel.rewriteTitle', () {
    late _FakeRepository repo;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      FlutterSecureStorage.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      const storage = FlutterSecureStorage();
      final prefService = PreferencesService(
        prefs: prefs,
        secureStorage: storage,
      );
      await getIt.reset();
      await configureDependencies();
      getIt.allowReassignment = true;
      getIt.registerLazySingleton<PreferencesService>(() => prefService);
      getIt.registerLazySingleton<UsageService>(() => UsageService(prefs));
      getIt.registerLazySingleton<LogService>(() => LogService(prefs));

      repo = _FakeRepository();
      container = ProviderContainer(
        overrides: [contentRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final settings = container.read(settingsViewModelProvider.notifier);
      await settings.setSelectedProvider(AiProvider.gemini);
      await settings.setSelectedModel('gemini-1.5-flash');
      await settings.setApiKey(AiProvider.gemini, 'fake-key');
    });

    Future<void> seedPost() async {
      final notifier = container.read(generateViewModelProvider.notifier);
      await notifier.generatePost('Initial text');
      expect(container.read(generateViewModelProvider).hasPost, isTrue);
    }

    test('applies only the title, grounded in the generated body', () async {
      await seedPost();
      final notifier = container.read(generateViewModelProvider.notifier);

      await notifier.rewriteTitle(TitleRewriteStyle.clickbait);

      // Grounding: current title as the field, generated body as the only
      // context, the style's instruction — nothing else is sent.
      expect(repo.lastText, 'Initial Title');
      expect(repo.lastFieldName, 'title');
      expect(repo.lastContext, _body);
      expect(repo.lastInstruction, TitleRewriteStyle.clickbait.instruction);

      final state = container.read(generateViewModelProvider);
      expect(state.status, GenerateState.success);
      expect(state.curatedPost!.title, 'Saka Sparks Arsenal Past Chelsea');
      // Body, hashtags and source are untouched.
      expect(state.curatedPost!.bodyMarkdown, _body);
      expect(state.curatedPost!.hashtags, ['Arsenal']);
      expect(state.canUndo, isTrue);
    });

    test('undo restores the previous title', () async {
      await seedPost();
      final notifier = container.read(generateViewModelProvider.notifier);
      await notifier.rewriteTitle(TitleRewriteStyle.engaging);
      expect(
        container.read(generateViewModelProvider).curatedPost!.title,
        isNot('Initial Title'),
      );

      expect(notifier.undoLastRefinement(), isTrue);
      final restored = container.read(generateViewModelProvider).curatedPost!;
      expect(restored.title, 'Initial Title');
      expect(restored.bodyMarkdown, contains('Arsenal beat Chelsea'));
    });

    test('empty AI result retries once then falls back with notice', () async {
      await seedPost();
      repo.rewriteResult = '   ';
      final notifier = container.read(generateViewModelProvider.notifier);

      await notifier.rewriteTitle(TitleRewriteStyle.faithful);

      final state = container.read(generateViewModelProvider);
      expect(state.status, GenerateState.success);
      expect(state.curatedPost!.title, 'Initial Title');
      expect(state.curatedPost!.bodyMarkdown, _body);
      expect(repo.rewriteCalls, 2);
      expect(state.titleRewriteNotice, contains('kept the original title'));
    });

    test(
      'invalid question triggers one correction retry then succeeds',
      () async {
        await seedPost();
        repo.scriptedResults = [
          'Adakah anda tahu Arsenal menang?',
          '{"title":"Adakah Arsenal menang 2-0 di Emirates?","style_applied":true}',
        ];
        final notifier = container.read(generateViewModelProvider.notifier);

        await notifier.rewriteTitle(TitleRewriteStyle.question);

        final state = container.read(generateViewModelProvider);
        expect(repo.rewriteCalls, 2);
        expect(repo.sentInstructions[1], contains('CORRECTION:'));
        expect(
          state.curatedPost!.title,
          'Adakah Arsenal menang 2-0 di Emirates?',
        );
        expect(state.titleRewriteNotice, isNull);
      },
    );

    test(
      'invalid question after retry keeps original title with notice',
      () async {
        await seedPost();
        repo.rewriteResult = 'Tanpa soalan langsung';
        final notifier = container.read(generateViewModelProvider.notifier);

        await notifier.rewriteTitle(TitleRewriteStyle.question);

        final state = container.read(generateViewModelProvider);
        expect(repo.rewriteCalls, 2);
        expect(state.curatedPost!.title, 'Initial Title');
        expect(state.titleRewriteNotice, contains('kept the original title'));
        expect(state.canUndo, isFalse);
      },
    );

    test(
      'model-declined style uses grounded alternative with notice',
      () async {
        await seedPost();
        repo.rewriteResult = '{"title":"Arsenal benam Chelsea 2-0 di Emirates","style_applied":false}';
        final notifier = container.read(generateViewModelProvider.notifier);

        await notifier.rewriteTitle(TitleRewriteStyle.clickbait);

        final state = container.read(generateViewModelProvider);
        expect(repo.rewriteCalls, 1);
        expect(
          state.curatedPost!.title,
          'Arsenal benam Chelsea 2-0 di Emirates',
        );
        expect(state.titleRewriteNotice, contains('grounded title'));
      },
    );

    test('every style tap anchors on the original generated title', () async {
      await seedPost();
      repo.scriptedResults = [
        'Saka Sparks Arsenal Past Chelsea',
        'Arsenal Benam Chelsea Di Emirates',
      ];
      final notifier = container.read(generateViewModelProvider.notifier);

      await notifier.rewriteTitle(TitleRewriteStyle.engaging);
      await notifier.rewriteTitle(TitleRewriteStyle.faithful);

      expect(repo.sentTexts, ['Initial Title', 'Initial Title']);
    });

    test('manual title edit becomes the next rewrite anchor', () async {
      await seedPost();
      repo.scriptedResults = [
        'Saka Sparks Arsenal Past Chelsea',
        'Arsenal Benam Chelsea Di Emirates',
      ];
      final notifier = container.read(generateViewModelProvider.notifier);

      await notifier.rewriteTitle(TitleRewriteStyle.engaging);
      notifier.saveEditedPost(title: 'My Handwritten Title');
      await notifier.rewriteTitle(TitleRewriteStyle.faithful);

      expect(repo.sentTexts, ['Initial Title', 'My Handwritten Title']);
      expect(
        container.read(generateViewModelProvider).titleRewriteNotice,
        isNull,
      );
    });

    test('manual title-only save changes only the title', () async {
      await seedPost();
      final notifier = container.read(generateViewModelProvider.notifier);

      notifier.saveEditedPost(title: 'My Handwritten Title');

      final state = container.read(generateViewModelProvider);
      expect(state.curatedPost!.title, 'My Handwritten Title');
      expect(state.curatedPost!.bodyMarkdown, _body);
      expect(state.canUndo, isTrue);
    });
  });
}
