import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart' show Alignment, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/repositories/card_repository.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/card_workflow_config.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/services/card_template_classifier.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_view_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CardGeneratorViewModel Tests', () {
    late ProviderContainer container;
    late CardGeneratorViewModel vm;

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

      container = ProviderContainer();
      vm = container.read(cardGeneratorViewModelProvider.notifier);
    });

    tearDown(() {
      container.dispose();
    });

    test('initial state has no undo/redo', () {
      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.canUndo, isFalse);
      expect(state.canRedo, isFalse);
      expect(state.undoStack, isEmpty);
      expect(state.redoStack, isEmpty);
    });

    test('updateHeadline creates snapshot and allows undo', () {
      vm.updateHeadline('Initial Title');
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.canUndo, isTrue);
      expect(state.canRedo, isFalse);
      expect(state.cardData, isA<SparseCard>());
      expect((state.cardData as SparseCard).headline, 'Initial Title');

      vm.updateHeadline('Second Title');
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.undoStack.length, 2);
      expect((state.cardData as SparseCard).headline, 'Second Title');

      // Test undo
      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.canRedo, isTrue);
      expect((state.cardData as SparseCard).headline, 'Initial Title');

      // Test redo
      vm.redo();
      state = container.read(cardGeneratorViewModelProvider);
      expect((state.cardData as SparseCard).headline, 'Second Title');
    });

    test('undo stack caps at 50 snapshots', () {
      for (int i = 1; i <= 55; i++) {
        vm.updateHeadline('Title $i');
      }

      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.undoStack.length, 50);
    });

    test('configuration setters update state and record undo history', () {
      vm.setTemplate(CardTemplate.detailedScoreboard);
      expect(
        container.read(cardGeneratorViewModelProvider).selectedTemplate,
        CardTemplate.detailedScoreboard,
      );
      expect(container.read(cardGeneratorViewModelProvider).canUndo, isTrue);

      vm.setRatio(CardRatio.story);
      expect(
        container.read(cardGeneratorViewModelProvider).selectedRatio,
        CardRatio.story,
      );

      vm.setImagePosition(ImagePosition.splitLeft);
      expect(
        container.read(cardGeneratorViewModelProvider).imagePosition,
        ImagePosition.splitLeft,
      );

      vm.setPhotoFilter(PhotoFilter.vintage);
      expect(
        container.read(cardGeneratorViewModelProvider).photoFilter,
        PhotoFilter.vintage,
      );

      vm.setHeadlineScale(1.1);
      expect(container.read(cardGeneratorViewModelProvider).headlineScale, 1.1);
    });

    test('updateCardField updates json-backed card data', () {
      // Set breaking news data
      vm.setTemplate(CardTemplate.breakingNews);
      vm.updateHeadline('Initial Breaking News');

      vm.updateCardField('subtext', 'Important context about the event');
      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.cardData, isNotNull);
    });

    test('shuffleDesign shuffles within the token system, keeps content', () {
      vm.updateHeadline('Keep me');
      vm.setPhotoFilter(PhotoFilter.blackWhite);
      final before = container.read(cardGeneratorViewModelProvider);
      vm.shuffleDesign();
      final after = container.read(cardGeneratorViewModelProvider);
      expect(after.cardData?.headline, before.cardData?.headline);
      expect(after.canUndo, isTrue);
      // No image attached: shuffle can only pick non-photo surfaces and
      // must never wander into legacy filter/blur noise.
      expect(
        after.surfaceMode,
        isIn([SurfaceMode.solid, SurfaceMode.gradient, SurfaceMode.grain]),
      );
      expect(after.photoFilter, PhotoFilter.blackWhite);
      expect(after.backgroundBlurRadius, before.backgroundBlurRadius);
    });

    test('surface setters sync legacy fields and round-trip undo/redo', () {
      vm.setSurfaceMode(SurfaceMode.duotone);
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.surfaceMode, SurfaceMode.duotone);
      expect(state.photoFilter, PhotoFilter.duotone);

      vm.setScrimStep(ScrimStep.strong);
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.scrimStep, ScrimStep.strong);
      expect(state.scrimOpacity, 0.75);

      vm.setBandPosition(BandPosition.bottomBand);
      vm.setDuotoneStrength(DuotoneStrength.soft);
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.bandPosition, BandPosition.bottomBand);
      expect(state.duotoneStrength, DuotoneStrength.soft);

      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.duotoneStrength, DuotoneStrength.medium);
      expect(state.bandPosition, BandPosition.bottomBand);

      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.bandPosition, BandPosition.topBand);

      vm.redo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.bandPosition, BandPosition.bottomBand);
    });

    test('setTemplate adapts existing data to the target template', () {
      vm.seedFromOcr(
        cardData: const CardData.breakingNews(
          headline: 'Big news',
          subtext: 'Details here',
          suggestedTemplate: CardTemplate.breakingNews,
        ),
        template: CardTemplate.breakingNews,
        brief: const CardBrief(
          headline: 'Big news',
          subtext: 'Details here',
          provider: AiProvider.gemini,
          modelId: 'test-model',
        ),
      );

      vm.setTemplate(CardTemplate.detailedScoreboard);
      final state = container.read(cardGeneratorViewModelProvider);
      expect(state.selectedTemplate, CardTemplate.detailedScoreboard);
      expect(state.cardData, isA<DetailedScoreboard>());
      final scoreboard = state.cardData as DetailedScoreboard;
      expect(scoreboard.homeTeam, 'Big news');
      expect(scoreboard.awayTeam, 'Details here');
    });

    test('updateCardListField writes lineup rows with undo', () {
      vm.setTemplate(CardTemplate.startingXI);
      vm.updateCardListField('starters', [
        {'number': '1', 'name': 'Alisson'},
        {'number': '4', 'name': 'Van Dijk'},
      ]);
      final state = container.read(cardGeneratorViewModelProvider);
      final data = state.cardData;
      expect(data, isA<StartingXI>());
      expect((data as StartingXI).starters.length, 2);
      expect(data.starters.first.name, 'Alisson');
      expect(state.canUndo, isTrue);
    });

    test('setCardBoolField toggles verification flags', () {
      vm.seedFromOcr(
        cardData: const CardData.transferNews(
          playerName: 'A',
          fromTeam: 'X',
          toTeam: 'Y',
        ),
        template: CardTemplate.transferNews,
        brief: const CardBrief(
          headline: 'Transfer',
          subtext: 'Done',
          provider: AiProvider.gemini,
          modelId: 'test-model',
        ),
      );
      vm.setCardBoolField('medicalCompleted', true);
      final state = container.read(cardGeneratorViewModelProvider);
      expect((state.cardData as TransferNews).medicalCompleted, isTrue);
    });

    test(
      'extractData: main provider classifies by default (AI-only)',
      () async {
        final fake = _FakeCardRepository();
        getIt.registerLazySingleton<ICardRepository>(() => fake);

        vm.seedFromOcr(
          cardData: const CardData.sparse(headline: 'seed'),
          template: CardTemplate.breakingNews,
          brief: const CardBrief(
            headline: 'JDT 2 - 1 Pahang',
            subtext: 'Full time di Stadium Sultan Ibrahim.',
            provider: AiProvider.gemini,
            modelId: 'main-model',
          ),
        );

        await vm.extractData('main-key');

        final state = container.read(cardGeneratorViewModelProvider);
        // The generating provider/model classifies — no local heuristic.
        expect(fake.classifyCalls, 1);
        expect(fake.lastClassifyProvider, AiProvider.gemini);
        expect(fake.lastClassifyModel, 'main-model');
        expect(fake.lastExtractTemplate, CardTemplate.detailedScoreboard);
        expect(state.selectedTemplate, CardTemplate.detailedScoreboard);
        expect(state.cardData, isA<DetailedScoreboard>());
      },
    );

    test('extractData: cheapAiFirst uses the cheap AI classifier', () async {
      final fake = _FakeCardRepository();
      getIt.registerLazySingleton<ICardRepository>(() => fake);
      await getIt<PreferencesService>().setApiKey(AiProvider.groq, 'groq-key');
      await getIt<PreferencesService>().setCardWorkflowConfig(
        const CardWorkflowConfig(
          classifyMode: CardClassifyMode.cheapAiFirst,
          classifierProvider: AiProvider.groq,
          fallbackProvider: AiProvider.gemini,
        ),
      );

      vm.seedFromOcr(
        cardData: const CardData.sparse(headline: 'seed'),
        template: CardTemplate.breakingNews,
        brief: const CardBrief(
          headline: 'Berita sukan',
          subtext: 'Sesuatu berlaku dalam dunia sukan tempatan semalam.',
          provider: AiProvider.gemini,
          modelId: 'main-model',
        ),
      );

      await vm.extractData('main-key');

      final state = container.read(cardGeneratorViewModelProvider);
      expect(fake.classifyCalls, 1);
      expect(fake.lastClassifyProvider, AiProvider.groq);
      expect(fake.lastClassifyModel, AiProvider.groq.defaultModelId);
      expect(fake.lastExtractTemplate, CardTemplate.detailedScoreboard);
      expect(state.selectedTemplate, CardTemplate.detailedScoreboard);
    });

    test('regenerateAllFields forces the selected template and restores locked fields', () async {
      final fake = _FakeCardRepository();
      getIt.registerLazySingleton<ICardRepository>(() => fake);
      await getIt<PreferencesService>().setApiKey(
        AiProvider.gemini,
        'main-key',
      );

      vm.seedFromOcr(
        cardData: const CardData.breakingNews(
          headline: 'Manual headline',
          subtext: '',
          suggestedTemplate: CardTemplate.breakingNews,
        ),
        template: CardTemplate.breakingNews,
        brief: const CardBrief(
          headline: 'Berita terkini',
          subtext: 'Isi berita',
          provider: AiProvider.gemini,
          modelId: 'main-model',
        ),
      );
      vm.toggleLockedField('headline');

      await vm.regenerateAllFields();

      final state = container.read(cardGeneratorViewModelProvider);
      expect(fake.lastExtractTemplate, CardTemplate.breakingNews);
      expect(state.selectedTemplate, CardTemplate.breakingNews);
      final data = state.cardData as BreakingNews;
      // Locked value survives the full re-extraction; unlocked refresh.
      expect(data.headline, 'Manual headline');
      expect(data.subtext, 'Fresh subtext');
    });

    test('fillGaps fills only blank unlocked fields', () async {
      final fake = _FakeCardRepository();
      getIt.registerLazySingleton<ICardRepository>(() => fake);
      await getIt<PreferencesService>().setApiKey(
        AiProvider.gemini,
        'main-key',
      );

      vm.seedFromOcr(
        cardData: const CardData.breakingNews(
          headline: 'Keep me',
          subtext: '',
          metrics: '1.2M views',
          suggestedTemplate: CardTemplate.breakingNews,
        ),
        template: CardTemplate.breakingNews,
        brief: const CardBrief(
          headline: 'Berita terkini',
          subtext: 'Isi berita',
          provider: AiProvider.gemini,
          modelId: 'main-model',
        ),
      );
      // A locked blank must stay blank even though extraction has a value.
      vm.toggleLockedField('subtext');

      await vm.fillGaps();

      final state = container.read(cardGeneratorViewModelProvider);
      expect(fake.lastExtractTemplate, CardTemplate.breakingNews);
      expect(state.selectedTemplate, CardTemplate.breakingNews);
      final data = state.cardData as BreakingNews;
      expect(data.headline, 'Keep me');
      expect(data.subtext, '');
      expect(data.metrics, '1.2M views');
    });

    test('reportFieldTrimmed toggles without recording undo history', () {
      vm.reportFieldTrimmed('headline', true);
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.trimmedFields, {'headline'});
      expect(state.isTrimmed('headline'), isTrue);
      expect(state.canUndo, isFalse);

      // Deduped: reporting the same value again is a no-op (no rebuild loop).
      vm.reportFieldTrimmed('headline', true);
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.trimmedFields, {'headline'});

      vm.reportFieldTrimmed('headline', false);
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.trimmedFields, isEmpty);
    });

    test('setShowGrainOverlay records snapshot and undoes', () {
      expect(
        container.read(cardGeneratorViewModelProvider).showGrainOverlay,
        isFalse,
      );
      vm.setShowGrainOverlay(true);
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.showGrainOverlay, isTrue);
      expect(state.canUndo, isTrue);

      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.showGrainOverlay, isFalse);
    });

    test('crop transform persists through snapshot undo and reset', () {
      final matrix = List<double>.generate(
        16,
        (i) =>
            i == 0 || i == 5 ? 2.0 : (i == 12 ? 10.0 : (i == 13 ? 20.0 : 0.0)),
      );
      vm.setCropTransform(matrix);
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.cropMatrix, matrix);
      expect(state.canUndo, isTrue);

      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.cropMatrix, isNull);

      vm.setCropTransform(matrix);
      vm.resetCrop();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.cropMatrix, isNull);
    });

    test('focal picking is ephemeral; setFocalPoint clamps, exits picking '
        'and undoes; resetCrop clears crop and focal', () {
      vm.setPickingFocalPoint(true);
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.isPickingFocalPoint, isTrue);
      expect(state.canUndo, isFalse);

      vm.setFocalPoint(const Offset(1.4, -0.2));
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.focalPoint, const Offset(1, 0));
      expect(state.isPickingFocalPoint, isFalse);
      expect(state.focalAlignment, const Alignment(1, -1));

      vm.undo();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.focalPoint, isNull);
      expect(state.focalAlignment, Alignment.center);

      vm.setFocalPoint(const Offset(0.25, 0.75));
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.focalAlignment, const Alignment(-0.5, 0.5));

      vm.clearFocalPoint();
      expect(container.read(cardGeneratorViewModelProvider).focalPoint, isNull);
      vm.undo();
      expect(
        container.read(cardGeneratorViewModelProvider).focalPoint,
        const Offset(0.25, 0.75),
      );

      vm.setCropTransform(List<double>.generate(16, (i) => i == 0 ? 2.0 : 0.0));
      vm.resetCrop();
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.cropMatrix, isNull);
      expect(state.focalPoint, isNull);
    });

    _FakeContentRepository registerFakeContentRepo() {
      final fake = _FakeContentRepository();
      getIt.registerLazySingleton<IContentRepository>(() => fake);
      return fake;
    }

    void seedBreaking({
      String headline = 'A very long headline indeed',
      String subtext = 'A long summary here too',
    }) {
      vm.seedFromOcr(
        cardData: CardData.breakingNews(
          headline: headline,
          subtext: subtext,
          suggestedTemplate: CardTemplate.breakingNews,
        ),
        template: CardTemplate.breakingNews,
        brief: const CardBrief(
          headline: 'Berita',
          subtext: 'Isi',
          provider: AiProvider.gemini,
          modelId: 'main-model',
        ),
      );
    }

    test(
      'shorten-to-fit passes char budget instruction, single field only',
      () async {
        final fake = registerFakeContentRepo();
        seedBreaking(headline: 'X' * 80, subtext: 'Keep this summary intact');
        vm.reportFieldTrimmed('headline', true);

        await vm.rewriteDynamicField(
          fieldKey: 'headline',
          provider: AiProvider.gemini,
          modelId: 'm',
          apiKey: 'k',
          shortenToFit: true,
          maxChars: 60,
        );

        expect(fake.rewriteCalls, hasLength(1));
        expect(fake.rewriteCalls.single.fieldName, 'headline');
        expect(fake.rewriteCalls.single.text, 'X' * 80);
        expect(
          fake.rewriteCalls.single.instruction,
          contains('at most 60 characters'),
        );
        expect(fake.rewriteCalls.single.instruction, contains('field only'));
        final data =
            container.read(cardGeneratorViewModelProvider).cardData
                as BreakingNews;
        expect(data.headline, 'Rewritten short');
        expect(data.subtext, 'Keep this summary intact');
      },
    );

    test('plain field polish passes no instruction', () async {
      final fake = registerFakeContentRepo();
      seedBreaking();

      await vm.rewriteDynamicField(
        fieldKey: 'headline',
        provider: AiProvider.gemini,
        modelId: 'm',
        apiKey: 'k',
      );

      expect(fake.rewriteCalls.single.instruction, isNull);
    });

    test(
      'shortenTrimmedFields rewrites trimmed fields, skips locked',
      () async {
        final fake = registerFakeContentRepo();
        seedBreaking(headline: 'H' * 70, subtext: 'S' * 100);
        vm.reportFieldTrimmed('headline', true);
        vm.reportFieldTrimmed('subtext', true);
        vm.toggleLockedField('subtext');

        await vm.shortenTrimmedFields(
          provider: AiProvider.gemini,
          modelId: 'm',
          apiKey: 'k',
        );

        expect(fake.rewriteCalls.map((c) => c.fieldName), ['headline']);
        expect(
          fake.rewriteCalls.single.instruction,
          contains('at most 60 characters'),
        );
        final data =
            container.read(cardGeneratorViewModelProvider).cardData
                as BreakingNews;
        expect(data.headline, 'Rewritten short');
        expect(data.subtext, 'S' * 100);
      },
    );

    test('toggleLockedField toggles without recording undo history', () {
      vm.toggleLockedField('headline');
      var state = container.read(cardGeneratorViewModelProvider);
      expect(state.lockedFields, {'headline'});
      expect(state.canUndo, isFalse);

      vm.toggleLockedField('headline');
      state = container.read(cardGeneratorViewModelProvider);
      expect(state.lockedFields, isEmpty);
    });
  });
}

/// Records rewriteField calls so shorten-to-fit scoping/instructions can be
/// asserted without network.
class _FakeContentRepository implements IContentRepository {
  final List<({String text, String fieldName, String? instruction})>
  rewriteCalls = [];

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
    rewriteCalls.add((
      text: text,
      fieldName: fieldName,
      instruction: instruction,
    ));
    return const ResultSuccess('Rewritten short');
  }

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
  }) async => const ResultError(UnknownFailure('unused'));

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
  }) async => const ResultError(UnknownFailure('unused'));

  @override
  Future<Result<String>> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    required String tone,
    required String defaultHashtags,
  }) async => const ResultSuccess('plain');
}

/// Records classify/extract calls and returns canned results so the
/// workflow orchestration can be tested without network or DI curators.
class _FakeCardRepository implements ICardRepository {
  int classifyCalls = 0;
  AiProvider? lastClassifyProvider;
  String? lastClassifyModel;
  AiProvider? lastExtractProvider;
  String? lastExtractModel;
  CardTemplate? lastExtractTemplate;

  @override
  Future<Result<CardTemplateClassification>> classifyCardTemplate({
    required CardBrief brief,
    required AiProvider provider,
    required String modelId,
    required String apiKey,
  }) async {
    classifyCalls++;
    lastClassifyProvider = provider;
    lastClassifyModel = modelId;
    return ResultSuccess(
      const CardTemplateClassification(
        template: CardTemplate.detailedScoreboard,
        confidence: 0.9,
        source: CardClassificationSource.ai,
      ),
    );
  }

  @override
  Future<Result<CardData>> extractCardData({
    required CardBrief brief,
    required AiProvider provider,
    required String modelId,
    required String apiKey,
    CardTemplate? template,
    bool isRefresh = false,
  }) async {
    lastExtractProvider = provider;
    lastExtractModel = modelId;
    lastExtractTemplate = template;
    if (template == CardTemplate.breakingNews) {
      return ResultSuccess(
        const CardData.breakingNews(
          headline: 'Rewritten headline',
          subtext: 'Fresh subtext',
          suggestedTemplate: CardTemplate.breakingNews,
        ),
      );
    }
    if (template == CardTemplate.detailedScoreboard) {
      return ResultSuccess(
        const CardData.detailedScoreboard(
          homeTeam: 'JDT',
          awayTeam: 'Pahang',
          homeScore: 2,
          awayScore: 1,
          homeScorers: "Arif 12' #JDT",
          suggestedTemplate: CardTemplate.detailedScoreboard,
        ),
      );
    }
    return ResultSuccess(
      const CardData.detailedScoreboard(
        homeTeam: 'Home',
        awayTeam: 'Away',
        suggestedTemplate: CardTemplate.detailedScoreboard,
      ),
    );
  }
}
