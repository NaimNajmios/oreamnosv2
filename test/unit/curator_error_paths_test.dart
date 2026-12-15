import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/core/error/failures.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/core/network/interceptors/auth_interceptor.dart';
import 'package:oreamnos/core/network/interceptors/error_interceptor.dart';
import 'package:oreamnos/core/network/interceptors/retry_interceptor.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/data/services/curators/gemini_curator.dart';
import 'package:oreamnos/data/services/curators/openai_compatible_curator.dart';
import 'package:oreamnos/domain/models/card_brief.dart';

class _StatusAdapter implements HttpClientAdapter {
  final int status;
  final Map<String, dynamic> data;
  _StatusAdapter(this.status, this.data);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(data)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter(this.status, this.data);
  final int status;
  final Map<String, dynamic> data;
  Object? lastData;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastData = options.data;
    return ResponseBody.fromBytes(
      utf8.encode(jsonEncode(data)),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

(ApiClient, _CapturingAdapter) _capturingApiClient(
  int status,
  Map<String, dynamic> data,
) {
  final adapter = _CapturingAdapter(status, data);
  final apiClient = ApiClient();
  apiClient.dio.httpClientAdapter = adapter;
  apiClient.dio.interceptors.clear();
  apiClient.dio.interceptors.addAll([
    AuthInterceptor(),
    RetryInterceptor(
      dio: apiClient.dio,
      maxRetries: 0,
      baseDelayMs: 10,
      maxDelayMs: 20,
    ),
    ErrorMappingInterceptor(),
  ]);
  return (apiClient, adapter);
}

ApiClient _fastApiClient(int status, Map<String, dynamic> data) {
  final apiClient = ApiClient();
  apiClient.dio.httpClientAdapter = _StatusAdapter(status, data);
  // Fast retry for tests (production uses 4x500ms->60s).
  apiClient.dio.interceptors.clear();
  apiClient.dio.interceptors.addAll([
    AuthInterceptor(),
    RetryInterceptor(
      dio: apiClient.dio,
      maxRetries: 1,
      baseDelayMs: 10,
      maxDelayMs: 20,
    ),
    ErrorMappingInterceptor(),
  ]);
  return apiClient;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Curator error paths', () {
    test('Gemini 429 surfaces RateLimitFailure', () async {
      final apiClient = _fastApiClient(429, {
        'error': {'message': 'quota exceeded'},
      });
      final curator = GeminiCurator(apiClient: apiClient);

      await expectLater(
        () => curator.generateStructuredPost(
          content: 'JDT won.',
          modelId: 'gemini-2.0-flash',
          apiKey: 'fake',
        ),
        throwsA(isA<RateLimitFailure>()),
      );
    });

    test('OpenAI-compat 429 surfaces RateLimitFailure', () async {
      final apiClient = _fastApiClient(429, {
        'error': {'message': 'rate limit'},
      });
      final curator = OpenAICompatibleCurator(
        'https://api.groq.com/openai/v1',
        apiClient: apiClient,
      );

      await expectLater(
        () => curator.generateStructuredPost(
          content: 'Arsenal won.',
          modelId: 'llama-3.3-70b-versatile',
          apiKey: 'fake',
        ),
        throwsA(isA<RateLimitFailure>()),
      );
    });

    test(
      'Gemini extractCardData passes raw text through (extractor parses later)',
      () async {
        final apiClient = _fastApiClient(200, {
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': 'this is not json at all {{{'},
                ],
              },
            },
          ],
        });
        final curator = GeminiCurator(apiClient: apiClient);

        final raw = await curator.extractCardData(
          brief: const CardBrief(
            headline: 'h',
            subtext: 'b',
            provider: AiProvider.gemini,
            modelId: 'gemini-2.0-flash',
          ),
          modelId: 'gemini-2.0-flash',
          apiKey: 'fake',
        );
        expect(raw, 'this is not json at all {{{');
      },
    );

    test('Gemini rewriteField malformed body surfaces ParseFailure', () async {
      final apiClient = _fastApiClient(200, {});
      final curator = GeminiCurator(apiClient: apiClient);

      await expectLater(
        () => curator.rewriteField(
          text: 'JDT menang',
          fieldName: 'headline',
          modelId: 'gemini-2.0-flash',
          apiKey: 'fake',
        ),
        throwsA(isA<ParseFailure>()),
      );
    });

    test('OpenAI rewriteField malformed body surfaces ParseFailure', () async {
      final apiClient = _fastApiClient(200, {});
      final curator = OpenAICompatibleCurator(
        'https://api.groq.com/openai/v1',
        apiClient: apiClient,
      );

      await expectLater(
        () => curator.rewriteField(
          text: 'JDT menang',
          fieldName: 'headline',
          modelId: 'llama-3.3-70b-versatile',
          apiKey: 'fake',
        ),
        throwsA(isA<ParseFailure>()),
      );
    });

    test('Gemini rewriteField 429 surfaces RateLimitFailure', () async {
      final apiClient = _fastApiClient(429, {
        'error': {'message': 'quota exceeded'},
      });
      final curator = GeminiCurator(apiClient: apiClient);

      await expectLater(
        () => curator.rewriteField(
          text: 'JDT menang',
          fieldName: 'headline',
          modelId: 'gemini-2.0-flash',
          apiKey: 'fake',
        ),
        throwsA(isA<RateLimitFailure>()),
      );
    });
  });

  group('rewriteField prompt routing', () {
    Map<String, dynamic> geminiReply() => {
      'candidates': [
        {
          'content': {
            'parts': [
              {'text': '{"title":"X","style_applied":true}'},
            ],
          },
        },
      ],
    };

    Map<String, dynamic> openAiReply() => {
      'choices': [
        {
          'message': {'content': '{"title":"X","style_applied":true}'},
        },
      ],
    };

    test(
      'card field rewrite (instruction, no context) uses field prompt',
      () async {
        final (apiClient, adapter) = _capturingApiClient(200, geminiReply());
        final curator = GeminiCurator(apiClient: apiClient);

        await curator.rewriteField(
          text: 'JDT menang besar',
          fieldName: 'headline',
          modelId: 'gemini-2.0-flash',
          apiKey: 'fake',
          instruction: 'Shorten to 20 characters',
        );

        final data = adapter.lastData as Map<String, dynamic>;
        final prompt = data['contents'][0]['parts'][0]['text'] as String;
        expect(
          prompt,
          contains('ADDITIONAL INSTRUCTION: Shorten to 20 characters'),
        );
        expect(prompt, isNot(contains('GROUNDING (strict)')));
        expect(prompt, isNot(contains('CURRENT TITLE')));
        expect(prompt, contains('Return ONLY the rewritten text'));
      },
    );

    test('grounded title rewrite (context) uses title JSON prompt', () async {
      final (apiClient, adapter) = _capturingApiClient(200, openAiReply());
      final curator = OpenAICompatibleCurator(
        'https://api.groq.com/openai/v1',
        apiClient: apiClient,
      );

      await curator.rewriteField(
        text: 'JDT menang',
        fieldName: 'title',
        modelId: 'llama-3.3-70b-versatile',
        apiKey: 'fake',
        context: 'JDT menang 2-0 di Larkin.',
        instruction: 'Make the title a truthful hook.',
      );

      final data = adapter.lastData as Map<String, dynamic>;
      final messages = data['messages'] as List<dynamic>;
      final userPrompt = messages[1]['content'] as String;
      final systemPrompt = messages[0]['content'] as String;
      expect(userPrompt, contains('GROUNDING (strict)'));
      expect(userPrompt, contains('CURRENT TITLE'));
      expect(userPrompt, contains('"style_applied"'));
      expect(systemPrompt, contains('JSON'));
    });
  });
}
