import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:dio/dio.dart';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/services/token_usage_side_channel.dart';
import 'package:oreamnos/domain/services/content_curator.dart';
import 'package:oreamnos/domain/services/card_prompt_manager.dart';
import 'package:oreamnos/domain/services/generation_prompt_manager.dart';
import 'package:oreamnos/domain/services/json_cleaner.dart';
import 'package:oreamnos/domain/services/response_cleanup.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/core/error/failures.dart';

class GeminiCurator implements IContentCurator {
  GeminiCurator({ApiClient? apiClient}) : _client = apiClient ?? ApiClient();

  final ApiClient _client;

  @visibleForTesting
  ApiClient get apiClient => _client;

  /// POSTs a generateContent payload. If Gemini hard-rejects the
  /// `responseSchema` (HTTP 400 naming `response_schema`), retries once
  /// without it — the schema stays in the prompt text and `JsonCleaner`
  /// still parses the output.
  Future<Response> _postGenerate({
    required String path,
    required Map<String, dynamic> data,
    required String apiKey,
    CancelToken? cancelToken,
  }) async {
    try {
      return await _client.post(
        path,
        data: data,
        // Generative requests stream nothing until the model finishes — the
        // pooled 15s receiveTimeout aborts mid-generation (and each aborted
        // attempt burns quota). Give generations their own receive window.
        cancelToken: cancelToken,
        options: Options(
          extra: {'apiKey': apiKey, 'provider': 'gemini'},
          receiveTimeout: AppConstants.generationReceiveTimeout,
        ),
      );
    } on DioException catch (e) {
      final config = data['generationConfig'];
      if (config is Map<String, dynamic> &&
          config.containsKey('responseSchema') &&
          _isSchemaRejection(e)) {
        final retryConfig = Map<String, dynamic>.from(config)
          ..remove('responseSchema');
        final retryData = Map<String, dynamic>.from(data)
          ..['generationConfig'] = retryConfig;
        return await _client.post(
          path,
          data: retryData,
          cancelToken: cancelToken,
          options: Options(
            extra: {'apiKey': apiKey, 'provider': 'gemini'},
            receiveTimeout: AppConstants.generationReceiveTimeout,
          ),
        );
      }
      rethrow;
    }
  }

  static bool _isSchemaRejection(DioException e) {
    if (e.response?.statusCode != 400) return false;
    final body = e.response?.data?.toString().toLowerCase() ?? '';
    return body.contains('response_schema') || body.contains('responseschema');
  }

  @override
  Future<String> generatePost({
    required String contentOrUrl,
    required String modelId,
    required String apiKey,
    required String tone,
    required String defaultHashtags,
  }) async {
    // Legacy delegates to structured then returns markdown
    final post = await generateStructuredPost(
      content: contentOrUrl,
      modelId: modelId,
      apiKey: apiKey,
      sourceUrl: null,
    );
    return post.rawMarkdown;
  }

  @override
  Future<CuratedPost> generateStructuredPost({
    required dynamic content,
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
  }) async {
    final resolvedSourceUrl =
        sourceUrl ?? (content is ExtractedArticle ? content.url : null);
    final resolvedSiteName =
        siteName ?? (content is ExtractedArticle ? content.siteName : null);
    // One source-text walk feeds both prompt builders and the length/structure
    // detectors; previously each builder walked the same article again.
    final sourceText = GenerationPromptManager.plainTextOf(content);
    final hasBullets = GenerationPromptManager.containsBulletPoints(sourceText);
    final isTechnical = GenerationPromptManager.isLongTechnicalContent(
      sourceText,
    );
    final systemPrompt = GenerationPromptManager.buildSystemPrompt(
      sourceUrl: resolvedSourceUrl,
      searchSources: searchSources,
      researchDigest: researchDigest,
      keepStructure: keepStructure,
      convertTimes: convertTimes,
      isFanModeEnabled: isFanModeEnabled,
      fanClubName: fanClubName,
      length: length,
      sourceText: sourceText,
      siteName: resolvedSiteName,
      authorDisplayName: authorDisplayName,
      candidateOutlet: candidateOutlet,
      isTwitter: isTwitter,
      hasBullets: hasBullets,
      isTechnical: isTechnical,
    );
    final userPrompt = imageBytes != null
        ? 'Extract football content from this screenshot (lineups, scores, '
              'stats, captions) and curate it per the schema. '
              'Return ONLY the JSON object.\n\n'
              '${GenerationPromptManager.buildUserPrompt(content, precomputedText: sourceText)}'
        : GenerationPromptManager.buildUserPrompt(
            content,
            precomputedText: sourceText,
          );

    final actualModelId = modelId.startsWith('models/')
        ? modelId
        : 'models/$modelId';
    final path =
        'https://generativelanguage.googleapis.com/v1beta/$actualModelId:generateContent';

    final requestParts = <Map<String, dynamic>>[
      {'text': userPrompt},
      if (imageBytes != null)
        {
          'inline_data': {
            'mime_type': imageMimeType ?? 'image/png',
            'data': base64Encode(imageBytes),
          },
        },
    ];

    Response response;
    try {
      response = await _postGenerate(
        path: path,
        data: {
          "system_instruction": {
            "parts": [
              {"text": systemPrompt},
            ],
          },
          "contents": [
            {"parts": requestParts},
          ],
          "generationConfig": {
            "temperature": 0.7,
            // Bound both latency and token burn; long posts with the strict
            // JSON schema used to run unbounded on the default token limit
            // and trip the (15s) receive timeout before completing.
            // Per-length caps (AppConstants) sized to the requested length
            // range so the post is not cut off mid-content;
            // `JsonCleaner.repairTruncated` remains the safety net.
            "maxOutputTokens": AppConstants.generationMaxTokensFor(length),
            "responseMimeType": "application/json",
            "responseSchema": GenerationPromptManager.geminiResponseSchema(
              keepStructure: keepStructure,
              convertTimes: convertTimes,
            ),
          },
        },
        apiKey: apiKey,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      if (e.requestOptions.extra.containsKey('failure')) {
        throw e.requestOptions.extra['failure'] as Failure;
      }
      rethrow;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Gemini API Error: ${response.statusCode} - ${response.data}',
      );
    }

    final data = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : (response.data is String
              ? jsonDecode(response.data as String) as Map<String, dynamic>
              : (response.data as Map).cast<String, dynamic>());

    // Side-channel: capture real token usage (Gemini usageMetadata) — keep skeleton minimal
    try {
      if (getIt.isRegistered<TokenUsageSideChannel>()) {
        getIt<TokenUsageSideChannel>().storeGemini(data, 'gemini');
      }
    } catch (_) {}

    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) {
      throw Exception('Gemini returned empty response');
    }

    final parts = candidates[0]['content']?['parts'] as List<dynamic>? ?? [];
    if (parts.isEmpty) {
      throw Exception('Gemini returned empty text parts');
    }

    final rawText = parts[0]['text'] as String;
    return _parseCuratedPost(
      rawText,
      resolvedSourceUrl,
      siteName: resolvedSiteName,
      authorDisplayName: authorDisplayName,
      candidateOutlet: candidateOutlet,
      isTwitter: isTwitter,
      keepStructure: keepStructure,
    );
  }

  @override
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
  }) async {
    final systemPrompt = GenerationPromptManager.buildSystemPrompt(
      sourceUrl: original.source.url,
      researchDigest: researchDigest,
      keepStructure: keepStructure,
      convertTimes: convertTimes,
      length: length,
      isFanModeEnabled: isFanModeEnabled,
      fanClubName: fanClubName,
      sourceText: original.rawMarkdown,
    );
    final userPrompt =
        '${GenerationPromptManager.buildRefinementPrompt(originalPost: original.rawMarkdown, refinements: refinements, includeSource: includeSource, researchDigest: researchDigest, convertTimes: convertTimes)}\n\nReturn ONLY the JSON object per the schema.';

    final actualModelId = modelId.startsWith('models/')
        ? modelId
        : 'models/$modelId';
    final path =
        'https://generativelanguage.googleapis.com/v1beta/$actualModelId:generateContent';

    Response response;
    try {
      response = await _postGenerate(
        path: path,
        data: {
          "system_instruction": {
            "parts": [
              {"text": systemPrompt},
            ],
          },
          "contents": [
            {
              "parts": [
                {"text": userPrompt},
              ],
            },
          ],
          "generationConfig": {
            "temperature": 0.7,
            // Per-length cap (see `generationMaxTokensFor`) so the refined
            // post is not cut off before meaningful content when the output
            // is long; the 90s receive window still bounds latency.
            "maxOutputTokens": AppConstants.generationMaxTokensFor(length),
            "responseMimeType": "application/json",
            "responseSchema": GenerationPromptManager.geminiResponseSchema(
              keepStructure: keepStructure,
              convertTimes: convertTimes,
            ),
          },
        },
        apiKey: apiKey,
        cancelToken: cancelToken,
      );
    } on DioException catch (e) {
      if (e.requestOptions.extra.containsKey('failure')) {
        throw e.requestOptions.extra['failure'] as Failure;
      }
      rethrow;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Gemini API Error: ${response.statusCode} - ${response.data}',
      );
    }

    final data = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : (response.data is String
              ? jsonDecode(response.data as String) as Map<String, dynamic>
              : (response.data as Map).cast<String, dynamic>());

    try {
      if (getIt.isRegistered<TokenUsageSideChannel>()) {
        getIt<TokenUsageSideChannel>().storeGemini(data, 'gemini');
      }
    } catch (_) {}

    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) {
      throw Exception('Gemini returned empty response');
    }
    final parts = candidates[0]['content']?['parts'] as List<dynamic>? ?? [];
    if (parts.isEmpty) {
      throw Exception('Gemini returned empty text parts');
    }
    return _parseCuratedPost(
      parts[0]['text'] as String,
      original.source.url,
      keepStructure: keepStructure,
    );
  }

  /// Decodes the model's JSON, falling back to a best-effort repair when the
  /// response was cut off by the output-token cap (unterminated JSON).
  static Future<Map<String, dynamic>> _decodeOrRepair(String rawText) async {
    try {
      return await JsonCleaner.decodeIsolate(rawText);
    } catch (_) {
      final repaired = JsonCleaner.repairTruncated(rawText);
      if (repaired == null) rethrow;
      return repaired;
    }
  }

  Future<CuratedPost> _parseCuratedPost(
    String rawText,
    String? sourceUrl, {
    String? siteName,
    String? authorDisplayName,
    String? candidateOutlet,
    bool isTwitter = false,
    bool keepStructure = false,
  }) async {
    try {
      final jsonMap = await _decodeOrRepair(rawText);
      // Backfill source.url for internal use only. NEVER derive
      // source.label from the URL/domain — leave it "" when the LLM
      // provides no content-based outlet (CuratedPost sanitizer enforces).
      if (jsonMap['source'] is Map) {
        final sm = jsonMap['source'] as Map<String, dynamic>;
        if ((sm['url'] == null ||
                (sm['url'] is String && (sm['url'] as String).isEmpty)) &&
            sourceUrl != null &&
            sourceUrl.isNotEmpty) {
          sm['url'] = sourceUrl;
          sm['domain'] = Uri.tryParse(sourceUrl)?.host;
        }
        // Seed label from content-based candidates only (never host).
        final currentLabel = (sm['label'] as String?) ?? '';
        if (currentLabel.trim().isEmpty) {
          final seed = _seedLabel(
            siteName: siteName,
            authorDisplayName: authorDisplayName,
            candidateOutlet: candidateOutlet,
            isTwitter: isTwitter,
          );
          if (seed != null && seed.isNotEmpty) sm['label'] = seed;
        }
      }
      return CuratedPost.fromJson(jsonMap, keepStructure: keepStructure);
    } catch (_) {
      // Fallback: clean markdown chatter then treat as markdown.
      // Label stays "" (never host); url preserved for internal use.
      SourceAttribution? src;
      if (sourceUrl != null && sourceUrl.isNotEmpty) {
        final seed = _seedLabel(
          siteName: siteName,
          authorDisplayName: authorDisplayName,
          candidateOutlet: candidateOutlet,
          isTwitter: isTwitter,
        );
        src = SourceAttribution(
          label: seed ?? '',
          url: sourceUrl,
          domain: Uri.tryParse(sourceUrl)?.host,
        );
      }
      return CuratedPost.fromMarkdownFallback(
        ResponseCleanup.cleanUpResponseWithMarkdown(rawText),
        source: src,
        keepStructure: keepStructure,
      );
    }
  }

  /// Content-based label seed only. Returns null when no outlet is known
  /// so the label stays blank instead of falling back to URL/host.
  String? _seedLabel({
    String? siteName,
    String? authorDisplayName,
    String? candidateOutlet,
    bool isTwitter = false,
  }) {
    final outlet = (candidateOutlet ?? '').trim();
    final site = (siteName ?? '').trim();
    final author = (authorDisplayName ?? '').trim();
    if (isTwitter) {
      if (outlet.isNotEmpty && author.isNotEmpty) return '$outlet via $author';
      // No confirmed outlet in content → blank (never handle/URL alone).
      return null;
    }
    if (site.isNotEmpty) return site;
    if (outlet.isNotEmpty) return outlet;
    return null;
  }

  @override
  Future<String> extractCardData({
    required CardBrief brief,
    required String modelId,
    required String apiKey,
    CardTemplate? template,
    bool isRefresh = false,
  }) async {
    final systemPrompt = CardPromptManager.buildSystemPrompt();
    final userPrompt = CardPromptManager.buildPrompt(
      template ?? CardTemplate.breakingNews,
      brief.promptContext,
      isRefresh,
    );

    final actualModelId = modelId.startsWith('models/')
        ? modelId
        : 'models/$modelId';
    final path =
        'https://generativelanguage.googleapis.com/v1beta/$actualModelId:generateContent';

    Response response;
    try {
      response = await _client.post(
        path,
        data: {
          "system_instruction": {
            "parts": [
              {"text": systemPrompt},
            ],
          },
          "contents": [
            {
              "parts": [
                {"text": userPrompt},
              ],
            },
          ],
          "generationConfig": {
            "temperature": 0.3,
            "topP": 1,
            "maxOutputTokens": 1024,
            "responseMimeType": "application/json",
          },
        },
        options: Options(
          extra: {'apiKey': apiKey, 'provider': 'gemini'},
          receiveTimeout: AppConstants.shortGenerationReceiveTimeout,
        ),
      );
    } on DioException catch (e) {
      if (e.requestOptions.extra.containsKey('failure')) {
        throw e.requestOptions.extra['failure'] as Failure;
      }
      rethrow;
    }

    if (response.statusCode != 200) {
      throw Exception(
        'Gemini API Error: ${response.statusCode} - ${response.data}',
      );
    }

    final data = response.data is Map<String, dynamic>
        ? response.data as Map<String, dynamic>
        : (response.data is String
              ? jsonDecode(response.data as String) as Map<String, dynamic>
              : (response.data as Map).cast<String, dynamic>());

    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) {
      throw Exception('Gemini returned empty response');
    }

    final parts = candidates[0]['content']?['parts'] as List<dynamic>? ?? [];
    if (parts.isEmpty) {
      throw Exception('Gemini returned empty text parts');
    }

    return parts[0]['text'] as String;
  }

  @override
  Future<String> classifyCardTemplate({
    required CardBrief brief,
    required String modelId,
    required String apiKey,
  }) async {
    final systemPrompt = CardPromptManager.buildClassificationSystemPrompt();
    final userPrompt = CardPromptManager.buildClassificationPrompt(
      brief.promptContext,
    );
    final actualModelId = modelId.startsWith('models/')
        ? modelId
        : 'models/$modelId';
    final path =
        'https://generativelanguage.googleapis.com/v1beta/$actualModelId:generateContent';
    Response response;
    try {
      response = await _client.post(
        path,
        data: {
          "system_instruction": {
            "parts": [
              {"text": systemPrompt},
            ],
          },
          "contents": [
            {
              "parts": [
                {"text": userPrompt},
              ],
            },
          ],
          "generationConfig": {
            "temperature": 0,
            "topP": 1,
            "maxOutputTokens": 80,
            "responseMimeType": "application/json",
          },
        },
        options: Options(
          extra: {'apiKey': apiKey, 'provider': 'gemini'},
          receiveTimeout: AppConstants.shortGenerationReceiveTimeout,
        ),
      );
    } on DioException catch (e) {
      if (e.requestOptions.extra.containsKey('failure')) {
        throw e.requestOptions.extra['failure'] as Failure;
      }
      rethrow;
    }
    if (response.statusCode != 200) {
      throw Exception(
        'Gemini API Error: ${response.statusCode} - ${response.data}',
      );
    }
    final data = response.data;
    final parts =
        data['candidates']?[0]?['content']?['parts'] as List<dynamic>?;
    if (parts == null || parts.isEmpty) {
      throw Exception('Gemini returned empty classification');
    }
    return parts[0]['text'] as String;
  }

  @override
  Future<String> rewriteField({
    required String text,
    required String fieldName,
    required String modelId,
    required String apiKey,
    String? context,
    String? instruction,
    CancelToken? cancelToken,
  }) async {
    try {
      final safeText = text
          .replaceAll('<<<FIELD>>>', '[FIELD]')
          .replaceAll('<<<END>>>', '[END]');
      // Grounded rewrite (post titles): one shared prompt builder owns the
      // rules so Gemini and the OpenAI-compatible path cannot drift.
      final prompt = (context != null || instruction != null)
          ? GenerationPromptManager.buildTitleRewritePrompt(
              currentTitle: text,
              generatedBody: context ?? '',
              instruction:
                  instruction ?? 'Rewrite the title faithfully and concisely.',
            )
          : 'You are a sports copy editor for Malaysian Malay (Bahasa Malaysia) audience.\n'
                'Rewrite the $fieldName below to be concise, grammatically correct Bahasa Malaysia, suitable for a social media graphic.\n'
                'Keep football terms in English in sentence case (e.g. "clean sheet", "hat-trick", not "CLEAN SHEET"). No emoji, no quotes, no extra formatting.\n'
                'Return ONLY the rewritten text.\n\n'
                '<<<FIELD>>>\n$safeText\n<<<END>>>';
      final actualModelId = modelId.startsWith('models/')
          ? modelId
          : 'models/$modelId';
      final path =
          'https://generativelanguage.googleapis.com/v1beta/$actualModelId:generateContent';
      final response = await _client.post(
        path,
        data: {
          "system_instruction": {
            "parts": [
              {
                "text": 'You are a concise Bahasa Malaysia copy editor. Output only the rewritten text, no quotes or formatting.',
              },
            ],
          },
          "contents": [
            {
              "parts": [
                {"text": prompt},
              ],
            },
          ],
          "generationConfig": {"temperature": 0.5, "maxOutputTokens": 256},
        },
        options: Options(
          extra: {'apiKey': apiKey, 'provider': 'gemini'},
          receiveTimeout: AppConstants.shortGenerationReceiveTimeout,
        ),
        cancelToken: cancelToken,
      );

      final data = response.data;
      final rewrittenText =
          data['candidates'][0]['content']['parts'][0]['text'] as String;
      return rewrittenText.trim();
    } on DioException catch (e) {
      final failure = e.requestOptions.extra['failure'];
      if (failure is Failure) throw failure;
      rethrow;
    } on Failure {
      rethrow;
    } catch (e) {
      // Response-shape failures (missing candidates/cast errors) surface
      // as a typed ParseFailure so the repository's Result fold keeps the
      // contract instead of sniffing an Exception string.
      throw ParseFailure('Failed to rewrite field: $e');
    }
  }
}
