import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/domain/models/vision_mode.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

import 'gemma_model_download_sheet.dart';

/// Chooses how screenshots are turned into text/cards.
class VisionModeDialog extends ConsumerWidget {
  const VisionModeDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const VisionModeDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final current = ref.watch(settingsViewModelProvider).visionMode;

    return AlertDialog(
      title: const Text('Vision extraction'),
      content: RadioGroup<VisionMode>(
        groupValue: current,
        onChanged: (selected) async {
          if (selected == null) return;
          if (AppConstants.enableLocalVlm && selected == VisionMode.localVlm) {
            // The multi-GB model is opt-in: confirm capability and install it
            // before persisting a mode that cannot run without it.
            final ready = await GemmaModelDownloadSheet.show(context);
            if (!ready || !context.mounted) return;
          }
          await ref
              .read(settingsViewModelProvider.notifier)
              .setVisionMode(selected);
          if (context.mounted) Navigator.of(context).pop();
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final mode in VisionMode.selectable)
              RadioListTile<VisionMode>(
                value: mode,
                title: Text(_title(mode)),
                subtitle: Text(
                  _subtitle(mode),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _title(VisionMode mode) => switch (mode) {
    VisionMode.auto => 'Auto (recommended)',
    VisionMode.onDeviceOnly => 'On-device · ML Kit',
    VisionMode.ppOcrOnly => 'On-device · PP-OCRv6',
    VisionMode.localVlm => 'On-device · AI Vision (Gemma)',
  };

  static String _subtitle(VisionMode mode) => switch (mode) {
    VisionMode.auto =>
      'Free cloud vision first, then ML Kit offline. No model download.',
    VisionMode.onDeviceOnly =>
      'Unlimited, offline — nothing leaves your phone.',
    VisionMode.ppOcrOnly =>
      'On-device PP-OCRv6 small. One-time ~30 MB model download, then offline '
          'scans: all text becomes a caption, stats also open as editable drafts.',
    VisionMode.localVlm =>
      'One-time ~2.6 GB model download, then offline AI-written captions. '
          'Needs 8 GB RAM and about 3 GB free storage.',
  };
}
