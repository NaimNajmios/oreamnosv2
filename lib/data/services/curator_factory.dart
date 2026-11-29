import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/core/network/api_client.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/domain/services/content_curator.dart';
import 'package:oreamnos/data/services/curators/gemini_curator.dart';
import 'package:oreamnos/data/services/curators/openai_compatible_curator.dart';

class CuratorFactory {
  static IContentCurator getCurator(
    AiProvider provider, {
    ApiClient? apiClient,
  }) {
    // Reuse the pooled client whenever DI is configured. Constructing a fresh
    // ApiClient here allocated a new Dio + interceptor chain for every
    // generation, refine, card extraction and fallback hop, so no connections
    // were ever reused. Tests that inject a mock client keep full control.
    final client = apiClient ?? _pooledClient();
    switch (provider) {
      case AiProvider.gemini:
        return GeminiCurator(apiClient: client);
      case AiProvider.groq:
      case AiProvider.openRouter:
      case AiProvider.cerebras:
        return OpenAICompatibleCurator(provider.baseUrl, apiClient: client);
    }
  }

  static ApiClient? _pooledClient() {
    try {
      return getIt.isRegistered<ApiClient>() ? getIt<ApiClient>() : null;
    } catch (_) {
      return null; // DI not initialised — curators fall back to ApiClient().
    }
  }
}
