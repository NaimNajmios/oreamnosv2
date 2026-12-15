import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../models/card_brief.dart';
import '../models/card_template.dart';
import '../models/curated_post.dart';

abstract class IContentCurator {
  /// Generates a social media post from the provided URL or text content.
  /// Legacy: returns raw markdown string for backward compat.
  Future<String> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required String tone,
    required String defaultHashtags,
  });

  /// Structured generation — returns CuratedPost with separate title/body/hashtags/source.
  ///
  /// [siteName]/[candidateOutlet]/[authorDisplayName]/[isTwitter] guide
  /// content-first source attribution. [sourceUrl] is stored internally only
  /// and must never be used to derive `source.label` (see [SourcePolicy]).
  Future<CuratedPost> generateStructuredPost({
    required dynamic content, // String or ExtractedArticle
    required String modelId,
    required String apiKey,
    String? sourceUrl,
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
  });

  /// Full refinement pipeline (Android `refinePost` parity): applies a list
  /// of refinement keys (`rephrase`, `recheck_flow`, `recheck_wording`) and/or
  /// free-text custom instructions (user pills) to [original] in one pass.
  /// Inherits the user's [length] selection and fan-mode context from the
  /// generating screen so the system prompt matches the original post.
  Future<CuratedPost> refinePost({
    required CuratedPost original,
    required List<String> refinements,
    required String modelId,
    required String apiKey,
    bool includeSource = true,
    bool keepStructure = false,
    bool convertTimes = true,
    String length = 'medium',
    bool isFanModeEnabled = false,
    String fanClubName = '',
    String? researchDigest,
    CancelToken? cancelToken,
  });

  /// Extracts structured JSON data from a generated post to be used for the Card Generator.
  /// [brief] is the sparse companion input (headline + hook). Implementations must use
  /// CardPromptManager.buildPrompt(template, brief.promptContext, isRefresh) and return raw JSON string.
  Future<String> extractCardData({
    required CardBrief brief,
    required String modelId,
    required String apiKey,
    CardTemplate? template,
    bool isRefresh = false,
  });

  /// Classifies a brief into the single best card template. Returns raw
  /// JSON text like `{"template_intent":"goal","confidence":0.9}` — the
  /// caller parses leniently. Kept deliberately tiny/cheap so a small
  /// model can do it; see `CardPromptManager.buildClassification*`.
  Future<String> classifyCardTemplate({
    required CardBrief brief,
    required String modelId,
    required String apiKey,
  });

  /// Rewrites a single field's [text].
  ///
  /// Passing [context] (the generated post body) selects the grounded
  /// title-rewrite prompt: the model may use only facts present in [context]
  /// and must follow [instruction], returning a structured title result.
  /// Without [context] this is the plain field polish used by the Card
  /// Generator; [instruction] (e.g. Shorten-to-fit) is still honoured there.
  Future<String> rewriteField({
    required String text,
    required String fieldName,
    required String modelId,
    required String apiKey,
    String? context,
    String? instruction,
    CancelToken? cancelToken,
  });
}
