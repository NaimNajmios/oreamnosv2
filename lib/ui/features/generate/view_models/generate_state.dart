import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/domain/models/research_context.dart';

import 'generate_view_model.dart';

part 'generate_state.freezed.dart';

@freezed
abstract class GenerateUiState with _$GenerateUiState {
  const GenerateUiState._();

  const factory GenerateUiState({
    @Default(PromptLength.medium) PromptLength promptLength,
    @Default(GenerateState.idle) GenerateState status,
    @Default(GeneratingStep.idle) GeneratingStep generatingStep,
    CuratedPost? curatedPost,
    @Default([]) List<String> historyStack,
    @Default([]) List<String> recentInputs,
    String? errorMessage,
    AiProvider? suggestedFallbackProvider,
    String? rateLimitWaitMessage,
    String? validationMessage,
    String? pendingInput,
    @Default(false) bool isResearchModeEnabled,
    @Default([]) List<String> searchSources,
    @Default(ResearchStatus.off) ResearchStatus researchStatus,
    String? researchMessage,
    String? researchQuery,
    @Default([]) List<ResearchSource> researchSources,
    @Default(0) int researchCredits,
    String? researchDigest,
    @Default(true) bool showTitle,
    @Default(false) bool uppercaseTitle,
    @Default(true) bool showHashtags,
    @Default(true) bool showSource,
    String? twitterExtractionUrl,
    @Default(false) bool isExtractingImage,
    @Default(false) bool keepStructure,
    @Default(true) bool convertUkTimes,
    @Default(false) bool isEditMode,
    @Default(<String>{}) Set<String> selectedPillIds,
    @Default(false) bool isFromShare,
    String? fallbackNotice,

    /// Explains why a title style could not be applied naturally/truthfully
    /// and a grounded fallback title was used instead. Cleared on the next
    /// rewrite, manual title edit, undo, reset or error.
    String? titleRewriteNotice,

    /// Local-OCR handoff to Card Studio. Set only when the user explicitly
    /// chose a local OCR engine; never produced by the cloud chain.
    CardData? pendingCardData,
    CardTemplate? pendingTemplate,
    @Default(<String>{}) Set<String> pendingOcrLowConfidenceKeys,
    String? pendingOcrNotice,

    /// Outcome of fetching content linked inside the pasted text
    /// (`LINKED CONTENT` appended blocks): the final resolved URL of the
    /// first appended block, and whether anything was appended, the fetch
    /// failed (text-only generation), or no link was involved.
    @Default('') String linkedUrl,
    @Default(LinkedContentStatus.none) LinkedContentStatus linkedContentStatus,
  }) = _GenerateUiState;

  bool get canUndo => historyStack.isNotEmpty;
  bool get hasPost => curatedPost != null;
  bool get isGenerating =>
      status == GenerateState.generating || status == GenerateState.researching;

  /// The Generate tab has two jobs: compose a source, then iterate on the
  /// result. `curatedPost` already is that boundary — deriving the stage from
  /// it (rather than storing a new Freezed field) keeps reset, cancel and
  /// share-intent replays on the existing single source of truth.
  GenerateUiStage get stage =>
      hasPost ? GenerateUiStage.result : GenerateUiStage.compose;
}

enum GenerateUiStage { compose, result }

/// Whether content linked inside the input text was fetched and appended
/// to the generation prompt. Surfaced in the compose/result UI so a failed
/// fetch is visible instead of a silent text-only fallback.
enum LinkedContentStatus { none, appended, failed }
