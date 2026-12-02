import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import 'package:oreamnos/data/services/background_generation_guard.dart';
import 'package:oreamnos/data/services/extraction_cache.dart';
import 'package:oreamnos/data/services/extraction/fallback_ladder.dart';
import 'package:oreamnos/data/services/extraction/html_fetcher.dart';
import 'package:oreamnos/data/services/log_service.dart';

import 'injection.config.dart';

final getIt = GetIt.instance;

@InjectableInit(
  initializerName: 'init',
  preferRelativeImports: true,
  asExtension: true,
)
Future<void> configureDependencies() async {
  await getIt.init();
  // Injectable cannot resolve the optional function-typed lifecycle reader,
  // so this seam is registered explicitly. Tests may override it.
  if (!getIt.isRegistered<BackgroundGenerationGuard>()) {
    getIt.registerLazySingleton<BackgroundGenerationGuard>(
      () => NotificationBackgroundGenerationGuard(getIt<LogService>()),
    );
  }
  // The ladder owns an ordered adapter list, which injectable cannot resolve
  // as a plain constructor dependency. Registered explicitly like the
  // background guard above.
  if (!getIt.isRegistered<ExtractionLadder>()) {
    getIt.registerLazySingleton<HtmlFetcher>(() => HtmlFetcher());
    getIt.registerLazySingleton<ExtractionCache>(() => ExtractionCache());
    getIt.registerLazySingleton<ExtractionLadder>(
      () => ExtractionLadder(
        fetcher: getIt<HtmlFetcher>(),
        cache: getIt<ExtractionCache>(),
      ),
    );
  }
}
