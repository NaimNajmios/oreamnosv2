// ignore_for_file: avoid_print
import 'dart:io';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/extraction/fallback_ladder.dart';
import 'package:oreamnos/data/services/extraction/url_canonicalizer.dart';

/// Batch probe for the extraction ladder.
///
/// Usage:
///   dart run tool/dev/scrape_probe.dart https://site/a https://site/b
///   dart run tool/dev/scrape_probe.dart --file=tool/dev/urls.txt
///
/// Prints method / quality / failure / word count / title / latency per URL.
Future<void> main(List<String> args) async {
  await configureDependencies();

  final urls = <String>[];
  for (final arg in args) {
    if (arg.startsWith('--file=')) {
      final file = File(arg.substring('--file='.length));
      if (file.existsSync()) {
        urls.addAll(
          file
              .readAsLinesSync()
              .map((line) => line.trim())
              .where((line) => line.isNotEmpty && !line.startsWith('#')),
        );
      }
    } else if (!arg.startsWith('--')) {
      urls.add(arg);
    }
  }
  if (urls.isEmpty) {
    urls.add(
      'https://www.espn.com/soccer/story/_/id/47288870/'
      'arsenal-mikel-arteta-critics-viktor-gyokeres',
    );
  }

  final ladder = getIt<ExtractionLadder>();
  for (final raw in urls) {
    final url = UrlCanonicalizer.normalize(raw);
    final stopwatch = Stopwatch()..start();
    try {
      final result = await ladder.extract(url);
      final words = result.text
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .length;
      print(
        '$url | method=${result.method ?? '-'} '
        '| quality=${result.quality?.toStringAsFixed(2) ?? '-'} '
        '| failure=${result.failure?.name ?? '-'} '
        '| words=$words | title=${result.pageTitle ?? '-'} '
        '| ${stopwatch.elapsedMilliseconds}ms',
      );
    } catch (e) {
      print('$url | ERROR: $e');
    }
  }
}
