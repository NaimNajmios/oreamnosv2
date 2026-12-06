import 'package:flutter/material.dart';

import 'editable_canvas_text.dart';

/// Text that shrinks to fit [maxLines] within the available width instead of
/// ellipsizing at the design size.
///
/// The fitted size is found by measuring with [TextPainter] (binary search
/// from the style's font size down to [minFontSize] in [stepGranularity]
/// steps). When even [minFontSize] cannot fit, the text ellipsizes at the
/// floor — that state is "trimmed" (reported in Batch 2 via `onTrimmed`).
///
/// With a [fieldKey] the text renders through [EditableCanvasText] at the
/// fitted size, so tap/double-tap canvas editing works exactly like the
/// fields that were always editable. Without one it is a plain fitted [Text]
/// (for nested/list-row values that have no top-level field to write back).
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    this.style,
    this.fieldKey,
    this.textAlign,
    this.maxLines,
    this.minFontSize = 8,
    this.stepGranularity = 1,
    this.onTrimmed,
  });

  final String text;
  final TextStyle? style;
  final String? fieldKey;
  final TextAlign? textAlign;
  final int? maxLines;
  final double minFontSize;
  final double stepGranularity;

  /// Invoked after layout when the fitted size differs from the minimum
  /// (i.e. the text had to shrink) or the text still does not fit at
  /// [minFontSize]. Reserved for trim reporting (Batch 2).
  final ValueChanged<bool>? onTrimmed;

  bool _fits(
    String text,
    TextStyle style,
    double maxWidth,
    int maxLines,
    TextScaler textScaler,
  ) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);
    if (painter.didExceedMaxLines) return false;
    final metrics = painter.computeLineMetrics();
    if (metrics.isEmpty) return true;
    final lineHeight = metrics.first.height;
    // Single-line fits are exact by construction; multi-line totals can
    // round up by a fraction of a pixel when rendered, so require slack.
    if (painter.height <= lineHeight + 0.5) return true;
    return painter.height + 0.5 <= maxLines * lineHeight;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = style ?? const TextStyle(fontSize: 14);
    final baseSize = baseStyle.fontSize ?? 14;
    final textScaler =
        MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;

    return LayoutBuilder(
      builder: (context, constraints) {
        var fittedSize = baseSize;
        var trimmed = false;
        final maxLines = this.maxLines;
        final maxWidth = constraints.maxWidth;
        if (maxLines != null &&
            maxLines > 0 &&
            maxWidth.isFinite &&
            text.isNotEmpty &&
            stepGranularity > 0) {
          // Candidate sizes from base down to the floor.
          final sizes = <double>[];
          for (var s = baseSize; s >= minFontSize; s -= stepGranularity) {
            sizes.add(s);
          }
          if (sizes.isEmpty || sizes.last != minFontSize) {
            sizes.add(minFontSize);
          }
          // Largest fitting size (fits() is monotonic in size).
          var lo = 0;
          var hi = sizes.length - 1;
          var best = -1;
          while (lo <= hi) {
            final mid = (lo + hi) ~/ 2;
            if (_fits(
              text,
              baseStyle.copyWith(fontSize: sizes[mid]),
              maxWidth,
              maxLines,
              textScaler,
            )) {
              best = mid;
              hi = mid - 1;
            } else {
              lo = mid + 1;
            }
          }
          if (best == -1) {
            fittedSize = minFontSize;
            trimmed = true;
          } else {
            fittedSize = sizes[best];
          }
        }

        final effectiveStyle = baseStyle.copyWith(fontSize: fittedSize);
        final callback = onTrimmed;
        if (callback != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            callback(trimmed);
          });
        }

        final key = fieldKey;
        if (key != null) {
          return EditableCanvasText(
            text,
            fieldKey: key,
            style: effectiveStyle,
            textAlign: textAlign,
            maxLines: maxLines,
            minFontSize: minFontSize,
            autoSize: false,
          );
        }
        return Text(
          text,
          style: effectiveStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}
