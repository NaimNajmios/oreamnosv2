import 'package:flutter/material.dart';

/// Editor-only overlay shown while the user picks a photo focal point.
/// The whole canvas becomes tappable; the tap position is reported back
/// normalized to 0..1 across the overlay (which exactly covers the card
/// stage). Rendered outside the export boundary via `CardStage.overlay`,
/// so it can never leak into an export.
class FocalPickOverlay extends StatelessWidget {
  const FocalPickOverlay({
    super.key,
    required this.onPick,
    required this.onCancel,
  });

  /// Called with the normalized (0..1, 0..1) tap position.
  final ValueChanged<Offset> onPick;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (details) {
        final box = context.findRenderObject() as RenderBox;
        final local = box.globalToLocal(details.globalPosition);
        if (box.size.width <= 0 || box.size.height <= 0) return;
        onPick(
          Offset(
            (local.dx / box.size.width).clamp(0.0, 1.0),
            (local.dy / box.size.height).clamp(0.0, 1.0),
          ),
        );
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(color: Colors.black.withValues(alpha: 0.18)),
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: Container(
              padding: const EdgeInsets.only(
                left: 14,
                right: 4,
                top: 4,
                bottom: 4,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.72),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Tap the photo to set the focal point',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('focal-pick-cancel'),
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Cancel focal picking',
                    onPressed: onCancel,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
