import 'package:flutter/material.dart' hide CardTheme;

import '../../../../../config/theme/card_theme.dart';

/// W/D/L form-guide dot strip (recent results, oldest → newest).
///
/// Parses compact form strings like "WWDLW" or "W W D L W"; unknown
/// characters are ignored. Colour is the only encoding: win = positive,
/// draw = ink38, loss = negative.
class FormDots extends StatelessWidget {
  const FormDots({super.key, required this.form, this.dotSize = 8});

  final String form;
  final double dotSize;

  static List<String> parse(String form) {
    return form
        .toUpperCase()
        .split('')
        .where((c) => c == 'W' || c == 'D' || c == 'L')
        .toList();
  }

  Color _colorFor(String result) => switch (result) {
    'W' => CardTheme.successColor,
    'L' => CardTheme.alertColor,
    _ => CardTheme.ink38,
  };

  @override
  Widget build(BuildContext context) {
    final results = parse(form);
    if (results.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: 'Recent form: ${results.join(' ')}',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < results.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Container(
              width: dotSize,
              height: dotSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _colorFor(results[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
