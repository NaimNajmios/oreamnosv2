import '../models/facebook_page_insights.dart';

/// One period-over-period comparison. A missing window yields a null
/// [difference]; callers render that as "no delta", never as zero.
class MetricDelta {
  const MetricDelta({required this.current, required this.previous});

  final int? current;
  final int? previous;

  int? get difference {
    final cur = current;
    final prev = previous;
    if (cur == null || prev == null) return null;
    return cur - prev;
  }

  bool get isNegative => (difference ?? 0) < 0;

  /// Signed compact string: `same`, `+1.2k`, `-3`. Null when either window is
  /// missing, so the caller can omit the delta entirely.
  String? compactSigned({String zero = 'same'}) {
    final diff = difference;
    if (diff == null) return null;
    if (diff == 0) return zero;
    final magnitude = compactMetric(diff.abs());
    return diff > 0 ? '+$magnitude' : '-$magnitude';
  }
}

/// Shared, pure delta computation. Used by the Publish Performance screen and
/// the home-screen widget snapshot builder (ADR-003).
abstract final class PerformanceDeltas {
  /// Qualified access for callers that already have a local `compactMetric`.
  static String compactMetric(int? value) => _compactMetric(value);

  static MetricDelta views(
    FacebookInsightTotals current,
    FacebookInsightTotals previous,
  ) => MetricDelta(current: current.mediaViews, previous: previous.mediaViews);

  static MetricDelta engagements(
    FacebookInsightTotals current,
    FacebookInsightTotals previous,
  ) =>
      MetricDelta(current: current.engagements, previous: previous.engagements);
}

/// Compact number formatter shared by the Publish hub and the widget payload.
String compactMetric(int? value) => _compactMetric(value);

String _compactMetric(int? value) {
  if (value == null) return '—';
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}m';
  if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
  return '$value';
}
