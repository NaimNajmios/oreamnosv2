import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:injectable/injectable.dart';

import '../../core/di/injection.dart';

import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/error/failures.dart';
import '../../data/models/ai_provider.dart';
import '../../data/services/curator_factory.dart';
import '../../domain/models/curated_post.dart';
import '../../domain/services/generation_prompt_manager.dart';
import '../../domain/services/kickoff_time_normalizer.dart';

abstract class IContentRepository {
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
  });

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
  });

  Future<Result<String>> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    required String tone,
    required String defaultHashtags,
  });

  Future<Result<String>> rewriteField({
    required String text,
    required String fieldName,
    required String modelId,
    required String apiKey,
    required AiProvider provider,
    String? context,
    String? instruction,
    CancelToken? cancelToken,
  });
}

@LazySingleton(as: IContentRepository)
class ContentRepository implements IContentRepository {
  /// Rewrites UK kick-off times to MYT before the model sees the source.
  /// Covers both payload shapes (`String` and `ExtractedArticle`).
  dynamic _normalizeTimes(
    dynamic content, {
    String? sourceDomain,
    String? siteName,
  }) {
    if (content is ExtractedArticle) {
      return content.copyWith(
        text: KickoffTimeNormalizer.normalizeForPrompt(
          content.text,
          sourceDomain: sourceDomain ?? content.domain,
          siteName: siteName ?? content.siteName,
        ),
      );
    }
    if (content is String) {
      return KickoffTimeNormalizer.normalizeForPrompt(
        content,
        sourceDomain: sourceDomain,
        siteName: siteName,
      );
    }
    return content;
  }

  String? _hostOf(String? url) =>
      (url == null || url.isEmpty) ? null : Uri.tryParse(url)?.host;

  Failure _mapError(Object e, StackTrace? st) {
    if (e is DioException) {
      final extra = e.requestOptions.extra['failure'];
      if (extra is Failure) return extra;
    }
    if (e is Failure) return e;
    final msg = e.toString().toLowerCase();
    if (msg.contains('429') ||
        msg.contains('rate limit') ||
        msg.contains('quota') ||
        msg.contains('resource_exhausted')) {
      return RateLimitFailure(e.toString());
    }
    if (msg.contains('401') ||
        msg.contains('403') ||
        msg.contains('unauthorized') ||
        msg.contains('invalid api key') ||
        msg.contains('permission')) {
      return AuthFailure(e.toString());
    }
    if (msg.contains('timeout') ||
        msg.contains('socketexception') ||
        msg.contains('failed host lookup') ||
        msg.contains('connection')) {
      return NetworkFailure(e.toString());
    }
    if (msg.contains('parse') || msg.contains('json')) {
      return ParseFailure(e.toString());
    }
    return UnknownFailure(e.toString());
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
  }) async {
    try {
      final curator = CuratorFactory.getCurator(provider);
      // One bounded, line-preserving squeeze for every provider, before time
      // normalisation so `_findDateNear` still sees line boundaries.
      final squeezedContent = GenerationPromptManager.squeezeForPrompt(content);
      final normalizedContent = convertTimes
          ? _normalizeTimes(
              squeezedContent,
              sourceDomain:
                  _hostOf(sourceUrl) ??
                  (content is ExtractedArticle ? content.domain : null),
              siteName:
                  siteName ??
                  (content is ExtractedArticle ? content.siteName : null),
            )
          : squeezedContent;
      final normalizedDigest = !convertTimes || researchDigest == null
          ? researchDigest
          : KickoffTimeNormalizer.normalizeForPrompt(researchDigest);
      final res = await curator.generateStructuredPost(
        content: normalizedContent,
        modelId: modelId,
        apiKey: apiKey,
        sourceUrl: sourceUrl,
        searchSources: searchSources,
        researchDigest: normalizedDigest,
        keepStructure: keepStructure,
        convertTimes: convertTimes,
        isFanModeEnabled: isFanModeEnabled,
        fanClubName: fanClubName,
        length: length,
        siteName: siteName,
        authorDisplayName: authorDisplayName,
        candidateOutlet: candidateOutlet,
        isTwitter: isTwitter,
        imageBytes: imageBytes,
        imageMimeType: imageMimeType,
        cancelToken: cancelToken,
      );
      return ResultSuccess(
        convertTimes ? KickoffTimeNormalizer.normalizeCuratedPost(res) : res,
      );
    } catch (e, st) {
      return ResultError(_mapError(e, st));
    }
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
    try {
      final curator = CuratorFactory.getCurator(provider);
      final normalizedOriginal = convertTimes
          ? KickoffTimeNormalizer.normalizeCuratedPost(original)
          : original;
      final res = await curator.refinePost(
        original: normalizedOriginal,
        refinements: refinements,
        modelId: modelId,
        apiKey: apiKey,
        includeSource: includeSource,
        keepStructure: keepStructure,
        convertTimes: convertTimes,
        length: length,
        isFanModeEnabled: isFanModeEnabled,
        fanClubName: fanClubName,
        researchDigest: !convertTimes || researchDigest == null
            ? researchDigest
            : KickoffTimeNormalizer.normalizeForPrompt(researchDigest),
        cancelToken: cancelToken,
      );
      return ResultSuccess(
        convertTimes ? KickoffTimeNormalizer.normalizeCuratedPost(res) : res,
      );
    } catch (e, st) {
      return ResultError(_mapError(e, st));
    }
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
    try {
      final curator = CuratorFactory.getCurator(provider);
      final res = await curator.generatePost(
        contentOrUrl: contentOrUrl,
        modelId: modelId,
        apiKey: apiKey,
        tone: tone,
        defaultHashtags: defaultHashtags,
      );
      return ResultSuccess(res);
    } catch (e, st) {
      return ResultError(_mapError(e, st));
    }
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
    try {
      final curator = CuratorFactory.getCurator(provider);
      final res = await curator.rewriteField(
        text: text,
        fieldName: fieldName,
        modelId: modelId,
        apiKey: apiKey,
        context: context,
        instruction: instruction,
        cancelToken: cancelToken,
      );
      return ResultSuccess(res);
    } catch (e, st) {
      return ResultError(_mapError(e, st));
    }
  }
}

final contentRepositoryProvider = Provider<IContentRepository>(
  (ref) => getIt<IContentRepository>(),
);
