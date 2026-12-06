import '../../data/models/ai_provider.dart';

/// How the Card Studio picks the template for a freshly generated post.
enum CardClassifyMode {
  /// Free local keyword/pattern heuristics first; cheap AI only when the
  /// heuristic confidence is low; configured fallback provider last.
  heuristicFirst,

  /// Cheap AI classifier first (configured provider), fallback provider
  /// second, local heuristics only if both AI attempts fail.
  cheapAiFirst,

  /// Classify with the provider/model that generated the post.
  mainProvider,

  /// No auto-classification: extraction keeps the manually selected
  /// template (legacy behaviour, LLM `template_intent` honoured).
  off,
}

/// Which provider/model performs the structured extraction after the
/// template is chosen.
enum CardExtractionMode {
  /// The provider/model that generated the post (best context/quality).
  mainFirst,

  /// Configured cheap classifier provider first, then fallback provider,
  /// then the main provider.
  cheapFirst,
}

/// Post-extraction fit-to-card refinement.
enum CardRefineMode {
  /// Extracted JSON is used exactly as returned (still normalised).
  off,

  /// Deterministic local cleanup: strip markdown/hashtags/URLs, collapse
  /// whitespace, sentence-aware fitting to registry character caps.
  local,

  /// Local cleanup plus an AI polish pass (configured classifier
  /// provider, fallback provider second) over the longest text fields.
  localAndAi,
}

/// Configurable Generate → Card workflow.
///
/// Persisted via `PreferencesService.cardWorkflowConfig`
/// (keys `card_workflow_*`) and editable in Settings → Card Studio.
class CardWorkflowConfig {
  final CardClassifyMode classifyMode;
  final AiProvider classifierProvider;
  final String classifierModelId;
  final AiProvider fallbackProvider;
  final CardExtractionMode extractionMode;
  final CardRefineMode refineMode;

  /// Cap on the brief body sent to classify/extract calls, so a very long
  /// generated post cannot inflate every card-studio request.
  final int inputMaxChars;

  const CardWorkflowConfig({
    this.classifyMode = CardClassifyMode.heuristicFirst,
    this.classifierProvider = AiProvider.groq,
    this.classifierModelId = '',
    this.fallbackProvider = AiProvider.gemini,
    this.extractionMode = CardExtractionMode.mainFirst,
    this.refineMode = CardRefineMode.local,
    this.inputMaxChars = 12000,
  });

  static const defaults = CardWorkflowConfig();

  @override
  bool operator ==(Object other) =>
      other is CardWorkflowConfig &&
      other.classifyMode == classifyMode &&
      other.classifierProvider == classifierProvider &&
      other.classifierModelId == classifierModelId &&
      other.fallbackProvider == fallbackProvider &&
      other.extractionMode == extractionMode &&
      other.refineMode == refineMode &&
      other.inputMaxChars == inputMaxChars;

  @override
  int get hashCode => Object.hash(
    classifyMode,
    classifierProvider,
    classifierModelId,
    fallbackProvider,
    extractionMode,
    refineMode,
    inputMaxChars,
  );

  CardWorkflowConfig copyWith({
    CardClassifyMode? classifyMode,
    AiProvider? classifierProvider,
    String? classifierModelId,
    AiProvider? fallbackProvider,
    CardExtractionMode? extractionMode,
    CardRefineMode? refineMode,
    int? inputMaxChars,
  }) {
    return CardWorkflowConfig(
      classifyMode: classifyMode ?? this.classifyMode,
      classifierProvider: classifierProvider ?? this.classifierProvider,
      classifierModelId: classifierModelId ?? this.classifierModelId,
      fallbackProvider: fallbackProvider ?? this.fallbackProvider,
      extractionMode: extractionMode ?? this.extractionMode,
      refineMode: refineMode ?? this.refineMode,
      inputMaxChars: inputMaxChars ?? this.inputMaxChars,
    );
  }

  /// AI providers to try for classification, in order, de-duplicated.
  /// (The local heuristic step is not represented here.)
  List<AiProvider> classifyAttempts(AiProvider mainProvider) {
    return switch (classifyMode) {
      CardClassifyMode.heuristicFirst || CardClassifyMode.cheapAiFirst =>
        _dedup([classifierProvider, fallbackProvider, mainProvider]),
      CardClassifyMode.mainProvider => [mainProvider],
      CardClassifyMode.off => const [],
    };
  }

  /// AI providers to try for structured extraction, in order.
  List<AiProvider> extractionAttempts(AiProvider mainProvider) {
    return switch (extractionMode) {
      CardExtractionMode.mainFirst => _dedup([mainProvider, fallbackProvider]),
      CardExtractionMode.cheapFirst => _dedup([
        classifierProvider,
        fallbackProvider,
        mainProvider,
      ]),
    };
  }

  static List<AiProvider> _dedup(List<AiProvider> providers) {
    final seen = <AiProvider>{};
    return [
      for (final p in providers)
        if (seen.add(p)) p,
    ];
  }
}
