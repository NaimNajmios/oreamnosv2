import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/gemma_model_manager.dart';
import 'package:oreamnos/data/services/gemma_vision_extractor.dart';
import 'package:oreamnos/domain/models/vision_failure.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';

/// First-use setup for the opt-in on-device generative vision model.
///
/// Never opened by the default Auto chain. Returns true only when the model
/// is installed and the caller may switch to `VisionMode.localVlm`.
class GemmaModelDownloadSheet extends ConsumerStatefulWidget {
  const GemmaModelDownloadSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      // Stay above the shell's floating nav overlay.
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => const GemmaModelDownloadSheet(),
    );
    return result ?? false;
  }

  @override
  ConsumerState<GemmaModelDownloadSheet> createState() =>
      _GemmaModelDownloadSheetState();
}

class _GemmaModelDownloadSheetState
    extends ConsumerState<GemmaModelDownloadSheet> {
  GemmaModelInfo? _info;
  GemmaDeviceInfo? _device;
  GemmaDownloadProgress? _progress;
  String? _error;
  bool _downloading = false;
  String _progressLabel = 'Downloading model';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await getIt<GemmaModelManager>().status();
      final device = await getIt<GemmaVisionExtractor>().deviceInfo();
      if (!mounted) return;
      setState(() {
        _info = info;
        _device = device;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not query on-device vision support.');
    }
  }

  /// Sideloads a model file the user already has (e.g. downloaded on a PC).
  Future<void> _pickModelFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['litertlm'],
    );
    if (result == null || result.files.isEmpty) return; // user cancelled
    final path = result.files.single.path;
    if (path == null) {
      setState(() => _error = 'Could not read that model file.');
      return;
    }
    setState(() {
      _downloading = true;
      _progressLabel = 'Importing model';
      _error = null;
      _progress = const GemmaDownloadProgress(
        0,
        GemmaModelManager.expectedBytes,
      );
    });
    try {
      await getIt<GemmaModelManager>().installFromFile(
        path,
        onProgress: _reportProgress,
      );
      await _load();
    } on VisionException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not import the model file.');
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _progressLabel = 'Downloading model';
        });
      }
    }
  }

  /// The manager already throttles callbacks to ~4/second; skip any rebuild
  /// that would not change the visible percentage.
  void _reportProgress(GemmaDownloadProgress p) {
    if (!mounted) return;
    if (p.received != p.total && _progress?.percent == p.percent) return;
    setState(() => _progress = p);
  }

  Future<void> _download() async {
    setState(() {
      _downloading = true;
      _progressLabel = 'Downloading model';
      _error = null;
      _progress = const GemmaDownloadProgress(
        0,
        GemmaModelManager.expectedBytes,
      );
    });
    try {
      await getIt<GemmaModelManager>().ensureInstalled(
        onProgress: _reportProgress,
      );
      await _load();
    } on VisionException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.friendlyMessage);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not install the vision model.');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _delete() async {
    await getIt<GemmaModelManager>().delete();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = _info;
    final device = _device;
    final unsupported = device != null && !device.supported;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.base,
          AppSpacing.sm,
          AppSpacing.base,
          AppSpacing.base,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Icon(Icons.memory_outlined, color: theme.colorScheme.primary),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'On-device AI vision',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Gemma E2B runs entirely on your phone. After a one-time '
              '${_gb(GemmaModelManager.expectedBytes)} GB download, scans work '
              'offline and no screenshot ever leaves the device. It needs at '
              'least ${GemmaModelManager.minDeviceMemoryGb} GB of RAM and about '
              '3 GB of free storage.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.md),
            if (unsupported)
              AppCard(
                child: Text(
                  device.reason ??
                      'This device cannot run on-device AI vision.',
                  style: theme.textTheme.bodySmall,
                ),
              )
            else if (info == null)
              const Center(child: CircularProgressIndicator())
            else if (info.isInstalled)
              AppCard(
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Colors.green),
                    const SizedBox(width: AppSpacing.sm),
                    const Expanded(
                      child: Text('Model installed and verified.'),
                    ),
                    TextButton(
                      onPressed: _downloading ? null : _delete,
                      child: const Text('Remove'),
                    ),
                  ],
                ),
              )
            else
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_progress != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LinearProgressIndicator(value: _progress!.fraction),
                          const SizedBox(height: 4),
                          Text(
                            '$_progressLabel — ${_progress!.percent}%',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Text(
                        _error!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  FilledButton.icon(
                    onPressed: _downloading ? null : _download,
                    icon: _downloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_outlined),
                    label: Text(
                      _downloading ? '$_progressLabel…' : 'Download model',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  OutlinedButton.icon(
                    onPressed: _downloading ? null : _pickModelFile,
                    icon: const Icon(Icons.folder_open_outlined),
                    label: const Text('Load model from file'),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(
                      'Already have the model? Pick the .litertlm file; '
                      'it is copied into the app and verified.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.65,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _downloading
                      ? () => getIt<GemmaModelManager>().cancel()
                      : () => Navigator.of(context).pop(false),
                  child: Text(_downloading ? 'Cancel' : 'Not now'),
                ),
                const SizedBox(width: AppSpacing.sm),
                FilledButton(
                  onPressed: info?.isInstalled == true && !_downloading
                      ? () => Navigator.of(context).pop(true)
                      : null,
                  child: const Text('Use AI Vision'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _gb(int bytes) =>
      (bytes / (1024 * 1024 * 1024)).toStringAsFixed(1);
}
