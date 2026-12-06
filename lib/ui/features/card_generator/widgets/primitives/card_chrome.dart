import 'package:flutter/material.dart' hide CardTheme;

import '../../../../../config/theme/card_theme.dart';
import '../../../../../config/theme/card_type.dart';
import '../../../../../domain/models/card_config.dart';
import 'crest_badge.dart';

/// Shared Broadcast Minimal card skeleton: 40px top bar (crest + kicker +
/// trailing chip), hairline, content zone, hairline, footer (meta left,
/// `@handle` right). Replaces per-canvas branding footers — attribution is
/// never a centered watermark.
///
/// Slots hide on empty: no crest label/path → no disc; no kicker → empty
/// top row space collapses to just the trailing widget; no handle/name
/// configured → footer right is empty (and the whole footer row hides when
/// both sides are empty and [config.showBrandFooter] is off).
class CardChrome extends StatelessWidget {
  const CardChrome({
    super.key,
    required this.config,
    required this.child,
    this.kicker,
    this.trailing,
    this.crestLabel,
    this.crestPath,
    this.footerLeft,
    this.footerRight,
    this.showTop = true,
    this.showFooter = true,
  });

  final CardConfig config;
  final Widget child;
  final String? kicker;
  final Widget? trailing;
  final String? crestLabel;
  final String? crestPath;
  final Widget? footerLeft;
  final Widget? footerRight;
  final bool showTop;
  final bool showFooter;

  Widget? get _defaultFooterRight {
    if (!config.showBrandFooter) return null;
    final handle = config.brandHandle?.trim() ?? '';
    if (handle.isNotEmpty) {
      return Text(
        handle.startsWith('@') ? handle : '@$handle',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: CardType.label.copyWith(color: CardTheme.ink38, fontSize: 11),
      );
    }
    final name = config.brandName?.trim() ?? '';
    if (name.isEmpty) return null;
    return Text(
      name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: CardType.label.copyWith(color: CardTheme.ink38, fontSize: 11),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasCrest =
        (crestPath != null && crestPath!.isNotEmpty) ||
        (crestLabel != null && crestLabel!.trim().isNotEmpty);
    final footerRightWidget = footerRight ?? _defaultFooterRight;
    final showFooterRow =
        showFooter && (footerLeft != null || footerRightWidget != null);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTop)
            SizedBox(
              height: 40,
              child: Row(
                children: [
                  if (hasCrest) ...[
                    CrestBadge(
                      imagePath: crestPath,
                      label: crestLabel ?? '',
                      size: 28,
                      color: config.theme.accent,
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      (kicker ?? '').toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: CardType.label.copyWith(
                        color: CardTheme.ink60,
                        fontSize: 11,
                        letterSpacing: 1.6,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          const _Hairline(),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: child,
            ),
          ),
          if (showFooterRow) ...[
            const _Hairline(),
            SizedBox(
              height: 36,
              child: Row(
                children: [
                  Expanded(child: footerLeft ?? const SizedBox.shrink()),
                  ?footerRightWidget,
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 1,
      child: ColoredBox(color: CardTheme.hairline),
    );
  }
}
