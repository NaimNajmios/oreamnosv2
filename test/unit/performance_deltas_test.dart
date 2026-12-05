import 'package:flutter_test/flutter_test.dart';
import 'package:oreamnos/domain/models/facebook_page_insights.dart';
import 'package:oreamnos/domain/services/performance_deltas.dart';

void main() {
  group('PerformanceDeltas', () {
    test('omits the delta when either window is missing', () {
      final delta = PerformanceDeltas.views(
        const FacebookInsightTotals(mediaViews: 120),
        const FacebookInsightTotals(),
      );
      expect(delta.difference, isNull);
      expect(delta.compactSigned(), isNull);
      expect(
        PerformanceDeltas.engagements(
          const FacebookInsightTotals(),
          const FacebookInsightTotals(engagements: 4),
        ).compactSigned(),
        isNull,
      );
    });

    test('reads zero difference as same, not a signed zero', () {
      final delta = PerformanceDeltas.views(
        const FacebookInsightTotals(mediaViews: 42),
        const FacebookInsightTotals(mediaViews: 42),
      );
      expect(delta.compactSigned(), 'same');
      expect(delta.isNegative, isFalse);
    });

    test('signs positive and negative differences with shared formatting', () {
      final up = PerformanceDeltas.views(
        const FacebookInsightTotals(mediaViews: 1300),
        const FacebookInsightTotals(mediaViews: 100),
      );
      final down = PerformanceDeltas.engagements(
        const FacebookInsightTotals(engagements: 3),
        const FacebookInsightTotals(engagements: 1203),
      );
      expect(up.compactSigned(), '+1.2k');
      expect(up.isNegative, isFalse);
      expect(down.compactSigned(), '-1.2k');
      expect(down.isNegative, isTrue);
    });

    test('uses the same compact thresholds as the Publish hub', () {
      expect(compactMetric(null), '—');
      expect(compactMetric(999), '999');
      expect(compactMetric(1500), '1.5k');
      expect(compactMetric(2_500_000), '2.5m');
      expect(
        PerformanceDeltas.views(
          const FacebookInsightTotals(mediaViews: 2_400_000),
          const FacebookInsightTotals(mediaViews: 100_000),
        ).compactSigned(),
        '+2.3m',
      );
    });
  });
}
