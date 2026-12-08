import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/repositories/card_repository.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_export_format.dart';
import 'package:oreamnos/core/repositories/content_repository.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/color_extractor.dart';
import 'package:oreamnos/data/services/export_service.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/card_config_snapshot.dart';
import 'package:oreamnos/domain/models/card_field.dart';
import 'package:oreamnos/domain/models/card_field_registry.dart';
import 'package:oreamnos/domain/models/card_workflow_config.dart';
import 'package:oreamnos/domain/services/card_content_refiner.dart';
import 'package:oreamnos/domain/services/card_data_normalizer.dart';
import 'package:oreamnos/domain/services/card_template_classifier.dart';

import 'card_generator_state.dart';

enum CardRatio {
  square(1 / 1, '1:1', 'IG Post • FB'),
  portrait45(4 / 5, '4:5', 'IG Portrait — best reach'),
  story(9 / 16, '9:16', 'Story • Reels • TikTok'),
  wide(16 / 9, '16:9', 'X / YouTube thumb'),
  photo34(3 / 4, '3:4', 'Classic photo');

  const CardRatio(this.ratio, this.label, this.hint);
  final double ratio;
  final String label;
  final String hint;
}

enum AppFont { defaultFont, classicSerif, typewriter }

final cardGeneratorViewModelProvider =
    NotifierProvider<CardGeneratorViewModel, CardGeneratorState>(
      CardGeneratorViewModel.new,
    );

class CardGeneratorViewModel extends Notifier<CardGeneratorState> {
  static const int _maxSnapshots = 50;

  late final ExportService _exportService;
  late final PreferencesService _prefsService;

  @override
  CardGeneratorState build() {
    _exportService = getIt<ExportService>();
    _prefsService = getIt<PreferencesService>();
    return CardGeneratorState(
      brandName: _prefsService.brandName,
      brandHandle: _prefsService.brandHandle,
      watermarkText: _prefsService.watermarkText.isNotEmpty
          ? _prefsService.watermarkText
          : (_prefsService.brandHandle.isNotEmpty
                ? _prefsService.brandHandle
                : null),
      showWatermark: _prefsService.showWatermark,
      showBrandFooter: _prefsService.showBrandFooter,
    );
  }

  void _saveSnapshot() {
    final current = state.toSnapshot();
    final newUndo = List<CardConfigSnapshot>.from(state.undoStack)
      ..add(current);
    if (newUndo.length > _maxSnapshots) {
      newUndo.removeAt(0);
    }
    state = state.copyWith(undoStack: newUndo, redoStack: []);
  }

  void undo() {
    if (!state.canUndo) return;
    final current = state.toSnapshot();
    final newUndo = List<CardConfigSnapshot>.from(state.undoStack);
    final snapshot = newUndo.removeLast();
    final newRedo = List<CardConfigSnapshot>.from(state.redoStack)
      ..add(current);

    _applySnapshot(snapshot, newUndo, newRedo);
  }

  void redo() {
    if (!state.canRedo) return;
    final current = state.toSnapshot();
    final newRedo = List<CardConfigSnapshot>.from(state.redoStack);
    final snapshot = newRedo.removeLast();
    final newUndo = List<CardConfigSnapshot>.from(state.undoStack)
      ..add(current);

    _applySnapshot(snapshot, newUndo, newRedo);
  }

  void _applySnapshot(
    CardConfigSnapshot snapshot,
    List<CardConfigSnapshot> undo,
    List<CardConfigSnapshot> redo,
  ) {
    state = state.copyWith(
      cardData: snapshot.cardData,
      selectedTemplate: snapshot.selectedTemplate,
      selectedRatio: snapshot.selectedRatio,
      selectedFont: snapshot.selectedFont,
      scrimOpacity: snapshot.scrimOpacity,
      useVignette: snapshot.useVignette,
      showGrainOverlay: snapshot.showGrainOverlay,
      headlineScale: snapshot.headlineScale,
      templateCompact: snapshot.templateCompact,
      backgroundImage: snapshot.backgroundImage,
      useAutoPalette: snapshot.useAutoPalette,
      extractedPalette: snapshot.extractedPalette,
      cropMatrix: snapshot.cropMatrix,
      focalPoint: snapshot.focalPoint,
      isPickingFocalPoint: false,
      watermarkText: snapshot.watermarkText,
      showWatermark: snapshot.showWatermark,
      watermarkImage: snapshot.watermarkImage,
      watermarkSize: snapshot.watermarkSize,
      watermarkOffset: snapshot.watermarkOffset,
      brandName: snapshot.brandName,
      brandHandle: snapshot.brandHandle,
      showBrandFooter: snapshot.showBrandFooter,
      surfaceMode: snapshot.surfaceMode,
      scrimStep: snapshot.scrimStep,
      duotoneStrength: snapshot.duotoneStrength,
      bandPosition: snapshot.bandPosition,
      imagePosition: snapshot.imagePosition,
      photoFilter: snapshot.photoFilter,
      imageOpacity: snapshot.imageOpacity,
      backgroundBlurRadius: snapshot.backgroundBlurRadius,
      badgeText: snapshot.badgeText,
      accentColor: snapshot.accentColor,
      previewScale: snapshot.previewScale,
      backgroundType: snapshot.backgroundType,
      presetBackground: snapshot.presetBackground,
      textShadowRadius: snapshot.textShadowRadius,
      textShadowColor: snapshot.textShadowColor,
      isGlowEnabled: snapshot.isGlowEnabled,
      headlineOffset: snapshot.headlineOffset,
      subtextOffset: snapshot.subtextOffset,
      microStatOffset: snapshot.microStatOffset,
      undoStack: undo,
      redoStack: redo,
    );
  }

  Future<void> initialize(CardBrief brief, String apiKey) async {
    final sparse = CardData.fromBrief(
      headline: brief.headline,
      subtext: brief.subtext,
      microStat: brief.microStat,
    );
    state = state.copyWith(
      brief: brief,
      cardData: sparse,
      lockedFields: const {},
    );
    // apiKey may be empty when only a configured cheap/fallback provider
    // has a key — extractData resolves per-provider keys itself.
    if (brief.modelId.isEmpty) return;
    await extractData(apiKey);
  }

  /// Seeds the studio with a locally extracted draft and skips the AI call.
  /// The card stays fully editable in Studio Deck until the user exports or
  /// publishes it.
  void seedFromOcr({
    required CardData cardData,
    required CardTemplate template,
    required CardBrief brief,
    Set<String> lowConfidenceKeys = const {},
    String? notice,
  }) {
    _saveSnapshot();
    final normalized = CardDataNormalizer.normalize(
      template,
      cardData.toJson(),
    );
    state = state.copyWith(
      brief: brief,
      cardData: cardData,
      selectedTemplate: template,
      missingFields: normalized.missingKeys,
      ocrSeeded: true,
      lockedFields: const {},
      ocrLowConfidenceKeys: lowConfidenceKeys,
      ocrNotice: notice,
      isExtracting: false,
      extractionError: null,
    );
  }

  /// Called by the screen after it has honoured (and cleared) an OCR seed.
  void consumeOcrSeed() {
    if (state.ocrSeeded) {
      state = state.copyWith(ocrSeeded: false);
    }
  }

  /// Generate → Card workflow (configurable, see CardWorkflowConfig):
  /// 1. classify the template (main provider by default, AI-only),
  /// 2. extract structured JSON with that template's schema (configured
  ///    provider order; keyless providers are skipped),
  /// 3. refine/fit long content to card caps (local, optionally AI polish),
  /// 4. sync the studio template to the extracted variant.
  Future<void> extractData(
    String apiKey, {
    bool isRefresh = false,
    CardTemplate? forcedTemplate,
  }) async {
    final b = state.brief;
    if (b == null || b.isEmpty) return;
    if (b.modelId.isEmpty) return;

    state = state.copyWith(isExtracting: true, extractionError: null);

    try {
      final repo = ref.read(cardRepositoryProvider);
      final workflow = _prefsService.cardWorkflowConfig;
      final brief = _briefForCard(b, workflow);

      final template =
          forcedTemplate ??
          (workflow.classifyMode == CardClassifyMode.off
              ? state.selectedTemplate
              : await _resolveTemplate(
                  brief: brief,
                  mainApiKey: apiKey,
                  workflow: workflow,
                  repo: repo,
                ));

      CardData? polished;
      Object? lastError;
      for (final provider in workflow.extractionAttempts(brief.provider)) {
        final key = await _apiKeyFor(provider, brief.provider, apiKey);
        if (key.isEmpty) continue;
        final model = _modelFor(
          provider,
          workflow: workflow,
          mainProvider: brief.provider,
          mainModelId: brief.modelId,
          classifier: provider == workflow.classifierProvider,
        );
        final result = await repo.extractCardData(
          brief: brief,
          provider: provider,
          modelId: model,
          apiKey: key,
          template: template,
          isRefresh: isRefresh,
        );
        final data = result.fold<CardData?>((data) => data, (failure) {
          lastError = failure;
          return null;
        });
        if (data != null) {
          polished = data;
          break;
        }
      }
      if (polished == null) {
        throw lastError ??
            Exception(
              'No configured provider key available for card extraction',
            );
      }

      CardData newCardData = polished;
      if (polished.headline.isEmpty && b.headline.isNotEmpty) {
        newCardData = polished.copyWithHeadline(b.headline);
      }

      final effectiveTemplate = newCardData.effectiveTemplate;
      if (workflow.refineMode != CardRefineMode.off) {
        newCardData = CardContentRefiner.refine(newCardData, effectiveTemplate);
      }
      if (workflow.refineMode == CardRefineMode.localAndAi) {
        newCardData = await _aiPolish(
          newCardData,
          effectiveTemplate,
          brief,
          apiKey,
          workflow,
        );
      }

      final normalized = CardDataNormalizer.normalize(
        effectiveTemplate,
        newCardData.toJson(),
      );

      state = state.copyWith(
        selectedTemplate: effectiveTemplate,
        cardData: newCardData,
        missingFields: normalized.missingKeys,
      );
    } catch (e) {
      state = state.copyWith(extractionError: e.toString());
    } finally {
      state = state.copyWith(isExtracting: false);
    }
  }

  /// Caps the brief body sent to card AI calls at a paragraph boundary so
  /// very long generated posts cannot inflate classification/extraction.
  CardBrief _briefForCard(CardBrief brief, CardWorkflowConfig workflow) {
    final full = brief.fullText;
    final cap = workflow.inputMaxChars;
    if (full == null || cap <= 0 || full.length <= cap) return brief;
    var cut = full.substring(0, cap);
    final paragraph = cut.lastIndexOf('\n');
    if (paragraph > cap * 0.6) cut = cut.substring(0, paragraph);
    return brief.copyWith(fullText: cut.trim());
  }

  Future<String> _apiKeyFor(
    AiProvider provider,
    AiProvider mainProvider,
    String mainApiKey,
  ) async {
    if (provider == mainProvider) return mainApiKey;
    return await _prefsService.getApiKey(provider) ?? '';
  }

  String _modelFor(
    AiProvider provider, {
    required CardWorkflowConfig workflow,
    required AiProvider mainProvider,
    required String mainModelId,
    bool classifier = false,
  }) {
    if (provider == mainProvider) return mainModelId;
    if (classifier &&
        provider == workflow.classifierProvider &&
        workflow.classifierModelId.trim().isNotEmpty) {
      return workflow.classifierModelId.trim();
    }
    return _prefsService.getSelectedModel(provider) ?? provider.defaultModelId;
  }

  Future<CardTemplate> _resolveTemplate({
    required CardBrief brief,
    required String mainApiKey,
    required CardWorkflowConfig workflow,
    required ICardRepository repo,
  }) async {
    // Classification is AI-only: by default the provider/model that
    // generated the post classifies its own output (best context).
    CardTemplateClassification? best;
    for (final provider in workflow.classifyAttempts(brief.provider)) {
      final key = await _apiKeyFor(provider, brief.provider, mainApiKey);
      if (key.isEmpty) continue;
      final model = _modelFor(
        provider,
        workflow: workflow,
        mainProvider: brief.provider,
        mainModelId: brief.modelId,
        classifier: true,
      );
      final result = await repo.classifyCardTemplate(
        brief: brief,
        provider: provider,
        modelId: model,
        apiKey: key,
      );
      CardTemplateClassification? candidate;
      result.fold((value) => candidate = value, (_) {});
      if (candidate == null) continue;
      if (provider == workflow.fallbackProvider &&
          provider != workflow.classifierProvider) {
        candidate = CardTemplateClassification(
          template: candidate!.template,
          confidence: candidate!.confidence,
          source: CardClassificationSource.fallback,
        );
      }
      if (best == null || candidate!.confidence > best.confidence) {
        best = candidate;
      }
      if (candidate!.confidence >= CardTemplateClassifier.aiAcceptThreshold) {
        return candidate!.template;
      }
    }

    return best?.template ?? state.selectedTemplate;
  }

  /// AI polish pass: rewrite only the longest text fields (max 3, bounded
  /// cost) through the existing per-field rewrite curator, then re-fit.
  /// Any failure keeps the locally refined value.
  Future<CardData> _aiPolish(
    CardData data,
    CardTemplate template,
    CardBrief brief,
    String mainApiKey,
    CardWorkflowConfig workflow,
  ) async {
    final descriptors = CardFieldRegistry.fieldsFor(template)
        .where(
          (f) =>
              (f.type == CardFieldType.text || f.type == CardFieldType.quote) &&
              f.maxChars > 0,
        )
        .toList();
    final json = Map<String, dynamic>.from(data.toJson());

    final candidates =
        descriptors.where((f) {
          final value = json[f.key];
          return value is String &&
              value.length >= 40 &&
              value.length > f.maxChars * 0.65 &&
              !CardDataNormalizer.isBlankValue(value);
        }).toList()..sort(
          (a, b) => (json[b.key] as String).length.compareTo(
            (json[a.key] as String).length,
          ),
        );
    if (candidates.isEmpty) return data;

    final contentRepo = getIt<IContentRepository>();
    final attempts = workflow.classifyAttempts(brief.provider);
    for (final field in candidates.take(3)) {
      final original = json[field.key] as String;
      for (final provider in attempts) {
        final key = await _apiKeyFor(provider, brief.provider, mainApiKey);
        if (key.isEmpty) continue;
        final model = _modelFor(
          provider,
          workflow: workflow,
          mainProvider: brief.provider,
          mainModelId: brief.modelId,
          classifier: true,
        );
        final result = await contentRepo.rewriteField(
          text: original,
          fieldName: field.label,
          modelId: model,
          apiKey: key,
          provider: provider,
        );
        String? rewritten;
        result.fold((value) => rewritten = value, (_) {});
        final cleaned = rewritten
            ?.trim()
            .replaceAll(RegExp(r'^["“”]+|["“”]+$'), '')
            .trim();
        if (cleaned != null && cleaned.isNotEmpty) {
          json[field.key] = CardContentRefiner.fitToCap(
            CardContentRefiner.cleanText(cleaned),
            field.maxChars,
          );
          break;
        }
      }
    }
    try {
      return CardData.fromJson(json);
    } catch (_) {
      return data;
    }
  }

  /// Records whether [fieldKey]'s canvas text currently trims (does not fit
  /// even at the minimum font size). Ephemeral feedback only — no snapshot,
  /// recomputed on every render by FitText/EditableCanvasText measurement.
  void reportFieldTrimmed(String fieldKey, bool trimmed) {
    final currently = state.trimmedFields.contains(fieldKey);
    if (currently == trimmed) return;
    final next = Set<String>.from(state.trimmedFields);
    trimmed ? next.add(fieldKey) : next.remove(fieldKey);
    state = state.copyWith(trimmedFields: next);
  }

  /// Toggles a Studio Deck field lock. Locked fields survive AI Rewrite
  /// All and are never overwritten by [fillGaps]. Manual edits still apply.
  void toggleLockedField(String fieldKey) {
    final next = Set<String>.from(state.lockedFields);
    next.contains(fieldKey) ? next.remove(fieldKey) : next.add(fieldKey);
    state = state.copyWith(lockedFields: next);
  }

  Map<String, dynamic> _lockedValues() {
    final json = state.cardData?.toJson();
    if (json == null || state.lockedFields.isEmpty) return const {};
    return {
      for (final key in state.lockedFields)
        if (json.containsKey(key)) key: json[key],
    };
  }

  /// Re-applies [values] (captured locked field values) over the current
  /// card data after a re-extraction replaced it wholesale.
  void _restoreLockedValues(Map<String, dynamic> values) {
    final data = state.cardData;
    if (data == null || values.isEmpty) return;
    final json = Map<String, dynamic>.from(data.toJson());
    var changed = false;
    for (final entry in values.entries) {
      if (json.containsKey(entry.key) && json[entry.key] != entry.value) {
        json[entry.key] = entry.value;
        changed = true;
      }
    }
    if (!changed) return;
    try {
      final restored = CardData.fromJson(json);
      final normalized = CardDataNormalizer.normalize(
        state.selectedTemplate,
        json,
      );
      state = state.copyWith(
        cardData: restored,
        missingFields: normalized.missingKeys,
      );
    } catch (_) {}
  }

  Future<void> regenerateAllFields() async {
    final provider = state.brief?.provider;
    if (provider == null) return;
    final apiKey = await _prefsService.getApiKey(provider) ?? '';
    final locked = _lockedValues();

    _saveSnapshot();
    // Manual template selection must survive a rewrite: honour the chosen
    // template instead of re-running auto-classification over it (same
    // pattern as _reprocessForTemplate).
    await extractData(
      apiKey,
      isRefresh: true,
      forcedTemplate: state.selectedTemplate,
    );
    _restoreLockedValues(locked);
  }

  /// Fills only blank, unlocked fields from a fresh forced-template
  /// extraction. Every non-blank (or locked) current value is preserved
  /// by Dart-side merge — the model never gets to rewrite kept fields.
  Future<void> fillGaps() async {
    final provider = state.brief?.provider;
    final before = state.cardData?.toJson();
    if (provider == null || before == null) return;
    final apiKey = await _prefsService.getApiKey(provider) ?? '';
    final locked = _lockedValues();
    final lockedKeys = locked.keys.toSet();

    _saveSnapshot();
    await extractData(
      apiKey,
      isRefresh: true,
      forcedTemplate: state.selectedTemplate,
    );

    final after = state.cardData;
    if (after == null) return;
    final afterJson = after.toJson();
    final merged = Map<String, dynamic>.from(afterJson);
    for (final entry in before.entries) {
      final key = entry.key;
      if (key == 'runtimeType' || key == 'suggestedTemplate') continue;
      if (lockedKeys.contains(key)) {
        merged[key] = entry.value;
      } else if (!CardDataNormalizer.isBlankValue(entry.value)) {
        merged[key] = entry.value;
      }
      // Blank current value: keep the freshly extracted one (already in
      // merged), which may itself be blank if the source lacks the data.
    }
    try {
      final mergedData = CardData.fromJson(merged);
      final normalized = CardDataNormalizer.normalize(
        state.selectedTemplate,
        merged,
      );
      state = state.copyWith(
        cardData: mergedData,
        missingFields: normalized.missingKeys,
      );
    } catch (_) {}
  }

  void setTemplate(CardTemplate template) {
    if (state.selectedTemplate == template) return;

    _saveSnapshot();

    final adapted = state.cardData?.adaptToTemplate(template);

    // Lossless switching: only pay for a re-extraction when the adapted
    // data still lacks fields the target template requires. Within the
    // Moment family adaptToTemplate preserves every field, so switching
    // goal → full-time etc. never re-prompts.
    final missing = adapted == null
        ? const <String>{}
        : CardDataNormalizer.normalize(template, adapted.toJson()).missingKeys;

    final templateKeys = CardFieldRegistry.fieldsFor(template)
        .map((f) => f.key)
        .toSet();
    state = state.copyWith(
      selectedTemplate: template,
      cardData: adapted,
      missingFields: adapted == null ? state.missingFields : missing,
      lockedFields: state.lockedFields.intersection(templateKeys),
    );

    if (missing.isNotEmpty && state.brief != null) {
      _reprocessForTemplate();
    }
  }

  Future<void> _reprocessForTemplate() async {
    final provider = state.brief?.provider;
    if (provider == null) return;
    final target = state.selectedTemplate;

    final apiKey = await _prefsService.getApiKey(provider) ?? '';
    // Manual template switch: extraction must honour the chosen template,
    // not re-run auto-classification over it.
    await extractData(apiKey, forcedTemplate: target);
  }

  void setRatio(CardRatio ratio) {
    _saveSnapshot();
    state = state.copyWith(selectedRatio: ratio);
  }

  void setFont(AppFont font) {
    _saveSnapshot();
    state = state.copyWith(selectedFont: font);
  }

  void setScrim(double value) {
    _saveSnapshot();
    state = state.copyWith(
      scrimOpacity: value.clamp(0.3, 0.75),
      scrimStep: ScrimStep.fromLegacyOpacity(value),
    );
  }

  /// Broadcast Minimal surface setters. Legacy fields are kept in sync
  /// where they still feed non-migrated renderers.
  void setSurfaceMode(SurfaceMode mode) {
    _saveSnapshot();
    state = state.copyWith(
      surfaceMode: mode,
      // Duotone mode is implemented by the legacy filter in the renderer;
      // keep it synced so panels/exports reading photoFilter stay truthful.
      photoFilter: mode == SurfaceMode.duotone
          ? PhotoFilter.duotone
          : state.photoFilter,
    );
  }

  void setScrimStep(ScrimStep step) {
    _saveSnapshot();
    state = state.copyWith(scrimStep: step, scrimOpacity: step.opacity);
  }

  void setDuotoneStrength(DuotoneStrength strength) {
    _saveSnapshot();
    state = state.copyWith(duotoneStrength: strength);
  }

  void setBandPosition(BandPosition position) {
    _saveSnapshot();
    state = state.copyWith(bandPosition: position);
  }

  void setShowGrainOverlay(bool v) {
    _saveSnapshot();
    state = state.copyWith(showGrainOverlay: v);
  }

  /// Persists the photo pan/zoom transform (Matrix4 storage) captured when
  /// a crop gesture ends. Null means identity (uncropped).
  void setCropTransform(List<double>? matrix) {
    _saveSnapshot();
    state = state.copyWith(cropMatrix: matrix);
  }

  /// Reset clears both the pan/zoom transform and the focal point —
  /// one "back to the photographer's framing" action.
  void resetCrop() {
    _saveSnapshot();
    state = state.copyWith(
      cropMatrix: null,
      focalPoint: null,
      isPickingFocalPoint: false,
    );
  }

  /// Arms/disarms focal picking. Ephemeral UI mode — no snapshot.
  void setPickingFocalPoint(bool picking) {
    state = state.copyWith(isPickingFocalPoint: picking);
  }

  /// Persists the tapped focal point (normalized 0..1, clamped), leaving
  /// picking mode. Snapshot-saving so undo restores the prior point.
  void setFocalPoint(Offset point) {
    _saveSnapshot();
    state = state.copyWith(
      focalPoint: Offset(point.dx.clamp(0.0, 1.0), point.dy.clamp(0.0, 1.0)),
      isPickingFocalPoint: false,
    );
  }

  /// Clears the focal point back to centre. Snapshot-saving.
  void clearFocalPoint() {
    _saveSnapshot();
    state = state.copyWith(focalPoint: null, isPickingFocalPoint: false);
  }

  void setVignette(bool v) {
    _saveSnapshot();
    state = state.copyWith(useVignette: v);
  }

  void setHeadlineScale(double v) {
    _saveSnapshot();
    state = state.copyWith(headlineScale: v.clamp(0.85, 1.15));
  }

  void toggleTemplateCompact() {
    _saveSnapshot();
    state = state.copyWith(templateCompact: !state.templateCompact);
  }

  void setBrandName(String? name) {
    _saveSnapshot();
    state = state.copyWith(brandName: name);
    _prefsService.setBrandName(name ?? '');
  }

  void setBrandHandle(String? handle) {
    _saveSnapshot();
    state = state.copyWith(brandHandle: handle);
    _prefsService.setBrandHandle(handle ?? '');
  }

  void setWatermarkText(String? text) {
    _saveSnapshot();
    state = state.copyWith(watermarkText: text);
    _prefsService.setWatermarkText(text ?? '');
  }

  void setShowWatermark(bool show) {
    _saveSnapshot();
    state = state.copyWith(showWatermark: show);
    _prefsService.setShowWatermark(show);
  }

  void setWatermarkSize(double size) {
    _saveSnapshot();
    state = state.copyWith(watermarkSize: size.clamp(24.0, 160.0));
  }

  void setWatermarkOffset(Offset offset) {
    // Clamp 0.05-0.95 to keep inside card, no snapshot for drag (high frequency)
    final clamped = Offset(
      offset.dx.clamp(0.05, 0.95),
      offset.dy.clamp(0.05, 0.95),
    );
    state = state.copyWith(watermarkOffset: clamped);
  }

  void commitWatermarkOffset(Offset offset) {
    _saveSnapshot();
    setWatermarkOffset(offset);
  }

  Future<void> pickWatermarkImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: source, imageQuality: 90);
      if (xfile != null) {
        _saveSnapshot();
        state = state.copyWith(
          watermarkImage: File(xfile.path),
          showWatermark: true,
        );
        _prefsService.setShowWatermark(true);
      }
    } catch (e) {
      debugPrint('pickWatermarkImage error: $e');
    }
  }

  void removeWatermarkImage() {
    _saveSnapshot();
    state = state.copyWith(watermarkImage: null);
  }

  void setImageOpacity(double v) {
    _saveSnapshot();
    state = state.copyWith(imageOpacity: v.clamp(0.2, 1.0));
  }

  void setBackgroundBlurRadius(double v) {
    _saveSnapshot();
    state = state.copyWith(backgroundBlurRadius: v.clamp(0.0, 25.0));
  }

  void setBadgeText(String? text) {
    _saveSnapshot();
    state = state.copyWith(badgeText: text?.isEmpty == true ? null : text);
  }

  void setAccentColor(Color? c) {
    _saveSnapshot();
    state = state.copyWith(accentColor: c);
  }

  void setPreviewScale(double v) {
    _saveSnapshot();
    state = state.copyWith(previewScale: v.clamp(0.8, 1.4));
  }

  void setBackgroundType(BackgroundType t) {
    _saveSnapshot();
    state = state.copyWith(backgroundType: t);
  }

  void setPresetBackground(PresetBackground? p) {
    _saveSnapshot();
    state = state.copyWith(
      presetBackground: p,
      backgroundType: BackgroundType.preset,
    );
  }

  void setTextShadow({double? radius, Color? color, bool? glow}) {
    _saveSnapshot();
    state = state.copyWith(
      textShadowRadius: radius ?? state.textShadowRadius,
      textShadowColor: color ?? state.textShadowColor,
      isGlowEnabled: glow ?? state.isGlowEnabled,
    );
  }

  void setShowBrandFooter(bool show) {
    _saveSnapshot();
    state = state.copyWith(showBrandFooter: show);
    _prefsService.setShowBrandFooter(show);
  }

  void setShowSafeZone(bool show) {
    state = state.copyWith(showSafeZone: show);
  }

  void setKitMode(KitMode mode) {
    _saveSnapshot();
    state = state.copyWith(kitMode: mode);
  }

  void saveDragSnapshot() => _saveSnapshot();

  /// Surprise-Me: shuffles *within* the Broadcast Minimal token system
  /// (surface mode × scrim step × band × duotone strength × headline
  /// scale). It never wanders into legacy visual noise (random filters,
  /// blur, glow, vignette). Content (`cardData`) is untouched; undoable.
  void shuffleDesign() {
    _saveSnapshot();
    final random = Random();
    final modes = state.backgroundImage != null
        ? SurfaceMode.values
        : const [SurfaceMode.solid, SurfaceMode.gradient, SurfaceMode.grain];
    SurfaceMode pick() => modes[random.nextInt(modes.length)];
    final mode = pick();
    final step = ScrimStep.values[random.nextInt(ScrimStep.values.length)];
    state = state.copyWith(
      surfaceMode: mode,
      scrimStep: step,
      scrimOpacity: step.opacity,
      duotoneStrength:
          DuotoneStrength.values[random.nextInt(DuotoneStrength.values.length)],
      bandPosition:
          BandPosition.values[random.nextInt(BandPosition.values.length)],
      photoFilter: mode == SurfaceMode.duotone
          ? PhotoFilter.duotone
          : state.photoFilter,
      backgroundType: mode == SurfaceMode.gradient
          ? BackgroundType.gradient
          : state.backgroundType,
      headlineScale: const [0.95, 1.0, 1.08][random.nextInt(3)],
    );
  }

  void updateElementOffset(String field, Offset offset) {
    final clamped = Offset(
      offset.dx.clamp(0.05, 0.95),
      offset.dy.clamp(0.05, 0.95),
    );
    if (field == 'headline') {
      state = state.copyWith(headlineOffset: clamped);
    } else if (field == 'subtext') {
      state = state.copyWith(subtextOffset: clamped);
    } else if (field == 'microStat') {
      state = state.copyWith(microStatOffset: clamped);
    }
  }

  void setActivePanel(String? panel) {
    state = state.copyWith(activePanel: panel);
  }

  void setFocusedField(String? field) {
    state = state.copyWith(focusedField: field);
  }

  void updateHeadline(String value) {
    _saveSnapshot();
    final v = value.trim();
    if (state.cardData == null) {
      state = state.copyWith(
        cardData: CardData.sparse(headline: v, subtext: ''),
      );
    } else {
      final d = state.cardData!;
      state = state.copyWith(
        cardData: d.map(
          playerSpotlight: (x) => x.copyWith(playerName: v),
          headlineQuote: (x) => x.copyWith(headline: v),
          topStats: (x) => x,
          transferNews: (x) => x.copyWith(playerName: v),
          breakingNews: (x) => x.copyWith(headline: v),
          matchPreview: (x) => x.copyWith(homeTeam: v),
          detailedScoreboard: (x) => x.copyWith(homeTeam: v),
          onThisDay: (x) => x.copyWith(headline: v),
          startingXI: (x) => x.copyWith(teamName: v),
          matchStatsComparison: (x) => x.copyWith(homeTeam: v),
          tableStandings: (x) => x.copyWith(leagueName: v),
          injuryReport: (x) => x.copyWith(teamName: v),
          sparse: (x) => x.copyWith(headline: v),
        ),
      );
    }
  }

  /// Numeric JSON keys coerced from editor strings (Android extractor
  /// `optInt/optFloat` parity for Deck list editing).
  static const _deckIntKeys = {
    'position',
    'played',
    'won',
    'drawn',
    'lost',
    'points',
    'yearsAgo',
    'homeScore',
    'awayScore',
    'goals',
    'assists',
  };
  static const _deckDoubleKeys = <String>{};
  static const _deckBoolKeys = {'isLongTerm', 'surgeryRequired'};

  static dynamic _coerceDeckValue(String key, dynamic value) {
    if (value is! String) return value;
    if (_deckIntKeys.contains(key)) return int.tryParse(value.trim()) ?? 0;
    if (_deckDoubleKeys.contains(key)) {
      return double.tryParse(value.trim()) ?? 0.0;
    }
    if (_deckBoolKeys.contains(key)) {
      final t = value.trim().toLowerCase();
      return t == 'true' || t == '1' || t == 'yes';
    }
    return value;
  }

  /// Freezed union discriminator for the selected template (factory names
  /// match `CardTemplate.name`; freeform edits the sparse fallback).
  static String _unionFor(CardTemplate template) =>
      template == CardTemplate.freeform ? 'sparse' : template.name;

  /// Replaces a list field (lineups, stats, standings, injuries, nominees)
  /// from Deck editor rows. Numbers/bools are coerced from strings. Seeds a
  /// fresh variant when no card data exists yet (pre-extraction editing).
  void updateCardListField(String key, List<Map<String, dynamic>> rows) {
    _saveSnapshot();

    final json =
        state.cardData?.toJson() ??
        {'runtimeType': _unionFor(state.selectedTemplate)};
    json[key] = rows
        .map((r) => r.map((k, v) => MapEntry(k, _coerceDeckValue(k, v))))
        .toList();

    try {
      final updatedData = CardData.fromJson(json);
      final normalized = CardDataNormalizer.normalize(
        state.selectedTemplate,
        json,
      );
      state = state.copyWith(
        cardData: updatedData,
        missingFields: normalized.missingKeys,
      );
    } catch (_) {}
  }

  /// Sets a top-level bool field (verified, medical flags) from Deck switches.
  void setCardBoolField(String key, bool value) {
    _saveSnapshot();

    final json =
        state.cardData?.toJson() ??
        {'runtimeType': _unionFor(state.selectedTemplate)};
    json[key] = value;

    try {
      final updatedData = CardData.fromJson(json);
      final normalized = CardDataNormalizer.normalize(
        state.selectedTemplate,
        json,
      );
      state = state.copyWith(
        cardData: updatedData,
        missingFields: normalized.missingKeys,
      );
    } catch (_) {}
  }

  void updateCardField(String key, String value) {
    if (state.cardData == null) return;
    _saveSnapshot();

    final json = state.cardData!.toJson();
    final cleanedVal = CardDataNormalizer.cleanValue(value);
    json[key] = cleanedVal;

    try {
      final updatedData = CardData.fromJson(json);
      final normalized = CardDataNormalizer.normalize(
        state.selectedTemplate,
        json,
      );
      state = state.copyWith(
        cardData: updatedData,
        missingFields: normalized.missingKeys,
      );
    } catch (e) {
      // Ignore parse errors if somehow mapping fails
    }
  }

  void setSolidBackgroundColor(Color color) {
    _saveSnapshot();
    state = state.copyWith(
      useAutoPalette: false,
      extractedPalette: [color, color],
    );
  }

  void updateSubtext(String value) {
    _saveSnapshot();
    final v = value.trim();
    if (state.cardData == null) {
      state = state.copyWith(
        cardData: CardData.sparse(headline: '', subtext: v),
      );
    } else {
      final d = state.cardData!;
      state = state.copyWith(
        cardData: d.map(
          playerSpotlight: (x) => x.copyWith(keyQuote: v),
          headlineQuote: (x) => x.copyWith(subtext: v),
          topStats: (x) => x,
          transferNews: (x) => x.copyWith(quote: v),
          breakingNews: (x) => x.copyWith(subtext: v),
          matchPreview: (x) => x.copyWith(competition: v),
          detailedScoreboard: (x) => x.copyWith(competition: v),
          onThisDay: (x) => x,
          startingXI: (x) => x.copyWith(manager: v),
          matchStatsComparison: (x) => x,
          tableStandings: (x) => x.copyWith(matchday: v),
          injuryReport: (x) => x,
          sparse: (x) => x.copyWith(subtext: v),
        ),
      );
    }
  }

  void updateMicroStat(String value) {
    _saveSnapshot();
    final v = value.trim();
    final isClear = v.isEmpty;
    if (state.cardData == null) {
      state = state.copyWith(
        cardData: CardData.sparse(
          headline: '',
          subtext: '',
          microStat: isClear ? null : v,
        ),
      );
    } else {
      final d = state.cardData!;
      state = state.copyWith(
        cardData: d.map(
          playerSpotlight: (x) => x.copyWith(keyQuote: v),
          headlineQuote: (x) => x,
          topStats: (x) => x,
          transferNews: (x) => x.copyWith(fee: v),
          breakingNews: (x) => x.copyWith(metrics: v),
          matchPreview: (x) => x,
          detailedScoreboard: (x) => x.copyWith(possession: v),
          onThisDay: (x) => x,
          startingXI: (x) => x.copyWith(formation: v),
          matchStatsComparison: (x) => x,
          tableStandings: (x) => x.copyWith(highlightedTeam: v),
          injuryReport: (x) => x,
          sparse: (x) => x.copyWith(microStat: isClear ? null : v),
        ),
      );
    }
  }

  void setImagePosition(ImagePosition position) {
    _saveSnapshot();
    state = state.copyWith(imagePosition: position);
  }

  void setPhotoFilter(PhotoFilter filter) {
    _saveSnapshot();
    state = state.copyWith(photoFilter: filter);
  }

  void setAutoPalette(bool v) {
    _saveSnapshot();
    state = state.copyWith(useAutoPalette: v);
  }

  /// Instruction for a shorten-to-fit rewrite: this field only, within the
  /// registry char budget when known, meaning/facts preserved.
  static String _shortenInstruction(int? maxChars) {
    final budget = maxChars != null && maxChars > 0
        ? ' in at most $maxChars characters including spaces'
        : ' more concisely';
    return 'Rewrite this field only,$budget, keeping the meaning and any '
        'names, numbers and facts. Output only the rewritten field text.';
  }

  Future<void> rewriteDynamicField({
    required String fieldKey,
    required AiProvider provider,
    required String modelId,
    required String apiKey,
    bool shortenToFit = false,
    int? maxChars,
  }) => _rewriteField(
    fieldKey,
    provider,
    modelId,
    apiKey,
    instruction: shortenToFit ? _shortenInstruction(maxChars) : null,
  );

  /// Batch shorten-to-fit: rewrites every currently trimmed field of the
  /// selected template (registry order, locked/blank fields skipped by
  /// [_rewriteField]) through the same single-field path. Each field lands
  /// as its own undo step, exactly like separate per-field shortens.
  Future<void> shortenTrimmedFields({
    required AiProvider provider,
    required String modelId,
    required String apiKey,
  }) async {
    final descriptors = CardFieldRegistry.fieldsFor(state.selectedTemplate)
        .where((f) => state.trimmedFields.contains(f.key))
        .toList();
    for (final field in descriptors) {
      await _rewriteField(
        field.key,
        provider,
        modelId,
        apiKey,
        instruction: _shortenInstruction(
          field.maxChars > 0 ? field.maxChars : null,
        ),
      );
    }
  }

  Future<void> _rewriteField(
    String field,
    AiProvider provider,
    String modelId,
    String apiKey, {
    String? instruction,
  }) async {
    final json = state.cardData?.toJson();
    final current = json?[field] as String? ?? '';
    if (CardDataNormalizer.isBlankValue(current)) return;
    if (state.isLocked(field)) return;

    final newRewriting = Set<String>.from(state.rewritingFields)..add(field);
    state = state.copyWith(rewritingFields: newRewriting, rewriteError: null);

    try {
      final repo = getIt<IContentRepository>();
      final res = await repo.rewriteField(
        text: current,
        fieldName: field,
        modelId: modelId,
        apiKey: apiKey,
        provider: provider,
        instruction: instruction,
      );
      res.fold(
        (rewritten) {
          final trimmed = rewritten.trim();
          if (trimmed.isEmpty) return;
          final clean = trimmed
              .replaceAll(RegExp(r'^["“”]+|["“”]+$'), '')
              .trim();
          updateCardField(field, clean);
        },
        (failure) {
          state = state.copyWith(rewriteError: failure.message);
        },
      );
    } catch (e) {
      state = state.copyWith(rewriteError: e.toString());
    } finally {
      final endRewriting = Set<String>.from(state.rewritingFields)
        ..remove(field);
      state = state.copyWith(rewritingFields: endRewriting);
    }
  }

  Future<void> pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final xfile = await picker.pickImage(source: source, imageQuality: 85);
      if (xfile != null) {
        _saveSnapshot();
        final palette = await ColorExtractor.extractPalette(xfile.path);
        state = state.copyWith(
          backgroundImage: File(xfile.path),
          extractedPalette: palette,
          // A freshly picked photo enters the token system as a band (or
          // duotone when that filter was already selected) — never as an
          // uncontrolled full-bleed opacity layer.
          surfaceMode: CardConfig.migrateSurfaceMode(
            hasImage: true,
            photoFilter: state.photoFilter,
          ),
          bandPosition: CardConfig.bandForImagePosition(state.imagePosition),
        );
      }
    } catch (e) {
      debugPrint('pickImage error: $e');
    }
  }

  void removeImage() {
    _saveSnapshot();
    final photoMode =
        state.surfaceMode == SurfaceMode.duotone ||
        state.surfaceMode == SurfaceMode.photoBand;
    state = state.copyWith(
      backgroundImage: null,
      extractedPalette: null,
      useAutoPalette: false,
      // Photo surfaces have nothing to show without a photo.
      surfaceMode: photoMode ? SurfaceMode.solid : state.surfaceMode,
    );
  }

  Future<List<int>> _captureForExport(
    GlobalKey boundaryKey,
    CardExportFormat format,
  ) {
    if (format == CardExportFormat.jpeg) {
      return _exportService.captureJpeg(
        boundaryKey,
        size: _exportSizeForRatio(state.selectedRatio),
      );
    }
    return _exportService.capturePng(
      boundaryKey,
      pixelRatio: _pixelRatioForRatio(state.selectedRatio),
    );
  }

  ExportSize _exportSizeForRatio(CardRatio ratio) {
    return switch (ratio) {
      CardRatio.square => ExportSize.square,
      CardRatio.portrait45 => ExportSize.portrait,
      CardRatio.story => ExportSize.story,
      CardRatio.wide => ExportSize.wide,
      CardRatio.photo34 => ExportSize.photo34,
    };
  }

  double _pixelRatioForRatio(CardRatio ratio) =>
      ExportService.pixelRatio(_exportSizeForRatio(ratio));

  Future<bool> saveToGallery(
    GlobalKey boundaryKey, {
    CardExportFormat format = CardExportFormat.png,
  }) async {
    try {
      final bytes = await _captureForExport(boundaryKey, format);
      return await _exportService.saveToGallery(
        bytes,
        filename: 'oreamnos_card.${format.extension}',
      );
    } catch (e) {
      return false;
    }
  }

  /// Shares the card image. Returns true on success, false on failure
  /// (previously silent via debugPrint only).
  Future<bool> shareCard(
    GlobalKey boundaryKey, {
    CardExportFormat format = CardExportFormat.png,
  }) async {
    try {
      final bytes = await _captureForExport(boundaryKey, format);
      await _exportService.shareImage(
        bytes,
        filename: 'oreamnos_card.${format.extension}',
        text: state.cardData?.headline ?? '',
      );
      return true;
    } catch (e) {
      debugPrint('Share error: $e');
      return false;
    }
  }

  /// Raw PNG bytes of the current card canvas at the selected ratio's
  /// export resolution (4:5 by default) — feeds the Facebook publish flow.
  Future<List<int>> captureCardBytes(GlobalKey boundaryKey) {
    return _exportService.capturePng(
      boundaryKey,
      pixelRatio: _pixelRatioForRatio(state.selectedRatio),
    );
  }
}
