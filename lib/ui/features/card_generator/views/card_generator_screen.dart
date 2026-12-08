import 'dart:io';

import 'package:flutter/material.dart' hide CardTheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/services/auto_scrim.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/app_snackbar.dart';
import 'package:oreamnos/ui/core/widgets/kickoff_mark.dart';
import 'package:oreamnos/ui/core/widgets/error_state.dart';
import 'package:oreamnos/ui/core/widgets/empty_state.dart';
import 'package:oreamnos/ui/core/widgets/enhanced_loading_card.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

import '../../generate/view_models/generate_view_model.dart';

import 'package:oreamnos/ui/features/facebook/view_models/facebook_view_model.dart';

import '../view_models/card_generator_view_model.dart';
import '../view_models/card_generator_state.dart';
import '../widgets/card_stage.dart';
import '../widgets/renderers/card_canvas_dispatcher.dart';
import '../widgets/card_background_renderer.dart';
import '../widgets/focal_pick_overlay.dart';

import 'package:oreamnos/data/services/motion_capture_service.dart';
import 'package:oreamnos/data/services/motion_export_service.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/models/card_export_format.dart';

import '../widgets/primitives/contrast_badge.dart';
import '../widgets/primitives/shader_grain_overlay.dart';
import '../widgets/primitives/motion_frame.dart';
import '../widgets/primitives/safe_zone_guide.dart';

import '../widgets/picsart_tool_dock.dart';
import '../widgets/export_bottom_sheet.dart';
import '../widgets/studio_deck_sheet.dart';

/// Card Studio — now Riverpod Consumer + legacy ViewModel hybrid (incremental).
/// Supports sealed 16-variant CardData via new dispatcher when available.
class CardGeneratorScreen extends ConsumerStatefulWidget {
  final CardBrief brief;
  final bool hasError;

  const CardGeneratorScreen({
    super.key,
    required this.brief,
    this.hasError = false,
  });

  @override
  ConsumerState<CardGeneratorScreen> createState() =>
      _CardGeneratorScreenState();
}

class _CardGeneratorScreenState extends ConsumerState<CardGeneratorScreen> {
  final GlobalKey _boundaryKey = GlobalKey();
  late CardBrief _activeBrief;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _activeBrief = widget.brief;
    _hasError = widget.hasError;

    // A local OCR handoff already seeded a reviewable draft. Entering the
    // route must not replace it with an AI extraction.
    if (ref.read(cardGeneratorViewModelProvider).ocrSeeded) {
      ref.read(cardGeneratorViewModelProvider.notifier).consumeOcrSeed();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _maybeShowDeckForMissing(),
      );
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (_hasError) return;

      // Auto-load from GenerateViewModel if brief is empty
      if (_activeBrief.isEmpty) {
        final generateVm = ref.read(generateViewModelProvider.notifier);
        if (generateVm.curatedPost != null) {
          final settings = ref.read(settingsViewModelProvider);
          final fallbackModel = settings.selectedModel?.isNotEmpty ?? false
              ? settings.selectedModel!
              : settings.selectedProvider.defaultModelId;
          _activeBrief = CardBrief.fromPost(
            title: generateVm.curatedPost!.title,
            bodyMarkdown: generateVm.curatedPost!.bodyMarkdown,
            provider: settings.selectedProvider,
            modelId: fallbackModel,
          );
        }
      }

      if (_activeBrief.isEmpty) return;

      String apiKey = '';
      try {
        apiKey =
            await ref
                .read(settingsViewModelProvider.notifier)
                .getApiKeyForProvider(_activeBrief.provider) ??
            '';
        if (apiKey.isEmpty) {
          if (!mounted) return;
          apiKey =
              await ref
                  .read(settingsViewModelProvider.notifier)
                  .getApiKeyForProvider(_activeBrief.provider) ??
              '';
        }
      } catch (_) {}
      if (!mounted) return;
      await ref
          .read(cardGeneratorViewModelProvider.notifier)
          .initialize(_activeBrief, apiKey);
      if (!mounted) return;
      setState(() {});
      _maybeShowDeckForMissing();
    });
  }

  /// Deck-first flow: when extraction lands with missing required fields,
  /// the field editor opens immediately because verifying data is the
  /// first need. A complete extraction goes straight to styling/export.
  void _maybeShowDeckForMissing() {
    if (!mounted) return;
    final state = ref.read(cardGeneratorViewModelProvider);
    if (state.cardData != null && state.missingFields.isNotEmpty) {
      StudioDeckSheet.show(context);
    }
  }

  void _showMotionPreview(BuildContext context) {
    final state = ref.read(cardGeneratorViewModelProvider);
    final data = state.cardData;
    if (data == null) return;

    const frameCount = 8;
    final keys = List.generate(frameCount, (_) => GlobalKey());
    final config = CardConfig(template: state.selectedTemplate);

    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.base),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Motion preview',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: 240,
                height: 300,
                child: Stack(
                  children: [
                    for (var i = 0; i < frameCount; i++)
                      RepaintBoundary(
                        key: keys[i],
                        child: MotionFrame(
                          progress: i / (frameCount - 1),
                          child: CardCanvasDispatcher(
                            cardData: data,
                            config: config,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FilledButton.icon(
                    icon: const Icon(Icons.gif_box_outlined),
                    label: const Text('Export GIF'),
                    onPressed: () => _exportMotion(context, keys),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportMotion(BuildContext context, List<GlobalKey> keys) async {
    try {
      final frames = await getIt<MotionCaptureService>().captureFrames(
        keys,
        pixelRatio: 1.5,
      );
      final gif = getIt<MotionExportService>().encodeGif(frames);
      final file = File('${Directory.systemTemp.path}/oreamnos_motion.gif');
      await file.writeAsBytes(gif);
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path)]));
    } catch (e) {
      if (!context.mounted) return;
      AppSnackBar.showError(context, 'Motion export failed: $e');
    }
  }

  Future<void> _handleSaveToGallery(CardExportFormat format) async {
    final vm = ref.read(cardGeneratorViewModelProvider.notifier);
    final success = await vm.saveToGallery(_boundaryKey, format: format);
    if (!mounted) return;
    if (success) {
      AppSnackBar.showSuccess(context, 'Card saved to gallery');
    } else {
      AppSnackBar.showError(context, 'Failed to save image');
    }
  }

  Future<void> _handleShare(CardExportFormat format) async {
    final vm = ref.read(cardGeneratorViewModelProvider.notifier);
    AppSnackBar.show(context, 'Preparing share…', icon: Icons.share_rounded);
    final success = await vm.shareCard(_boundaryKey, format: format);
    if (!mounted) return;
    if (success) {
      AppSnackBar.showSuccess(context, 'Share sheet opened');
    } else {
      AppSnackBar.showError(context, 'Failed to share card');
    }
  }

  /// Captures the card PNG to a temp file, seeds the Facebook draft with
  /// the image attached (caption = the source post's body, already
  /// plain-text by startDraft) and opens the compose screen.
  Future<void> _handlePublishToFacebook() async {
    final vm = ref.read(cardGeneratorViewModelProvider.notifier);
    Haptics.lightImpact();
    try {
      final generateVm = ref.read(generateViewModelProvider.notifier);
      final captionSource =
          generateVm.curatedPost?.bodyMarkdown ??
          ref.read(cardGeneratorViewModelProvider).cardData?.headline ??
          '';
      final bytes = await vm.captureCardBytes(_boundaryKey);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/oreamnos_card_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes);
      ref
          .read(facebookDraftProvider.notifier)
          .startDraft(captionSource, imagePath: file.path);
      if (!mounted) return;
      context.push(RoutePaths.facebookCompose);
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.showError(context, 'Failed to prepare the card image');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final vm = ref.watch(cardGeneratorViewModelProvider);
        final theme = Theme.of(context);

        // Invalid entry (deep link / empty brief)
        if (_hasError || _activeBrief.isEmpty) {
          return Scaffold(
            appBar: AppBar(
              title: Text(
                'Card Studio',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            body: EmptyState(
              title: 'No card data',
              description: 'Go to Generate to create a post first. Your card will appear here automatically.',
              icon: Icons.image_not_supported_rounded,
              illustrationStyle: EmptyIllustrationStyle.kickoff,
              actionLabel: 'Go to Generate',
              onAction: () => context.go(RoutePaths.generate),
            ),
          );
        }

        final hasData = vm.cardData != null;

        return Scaffold(
          appBar: AppBar(
            leading: const Padding(
              padding: EdgeInsets.only(left: 12),
              child: Center(child: KickoffAppBarMark(size: 28)),
            ),
            title: Text(
              'Card Studio',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),
            actions: [
              if (hasData) ...[
                IconButton(
                  tooltip: 'Motion preview',
                  icon: const Icon(Icons.animation_outlined, size: 20),
                  onPressed: () => _showMotionPreview(context),
                ),
                IconButton(
                  tooltip: 'Carousel Studio',
                  icon: const Icon(Icons.view_carousel_outlined, size: 20),
                  onPressed: () => context.go(RoutePaths.carousel),
                ),
                IconButton(
                  tooltip: 'Publish to Facebook',
                  icon: const Icon(Icons.facebook_rounded, size: 20),
                  onPressed: _handlePublishToFacebook,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 8,
                  ),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.ios_share_rounded, size: 18),
                    label: const Text(
                      'Export',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onPressed: () {
                      Haptics.lightImpact();
                      ExportBottomSheet.show(
                        context,
                        onSaveToGallery: _handleSaveToGallery,
                        onShare: _handleShare,
                      );
                    },
                  ),
                ),
              ],
            ],
          ),
          body: _buildBody(context, vm, ref, theme, hasData),
        );
      },
    );
  }

  Widget _buildBody(
    BuildContext context,
    CardGeneratorState state,
    WidgetRef ref,
    ThemeData theme,
    bool hasData,
  ) {
    // Extracting — keep stage visible with seeded data if available
    if (state.isExtracting && !hasData) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xxl),
          child: EnhancedLoadingCard(stage: LoadingStage.polishing),
        ),
      );
    }

    if (state.extractionError != null && !hasData) {
      return ErrorState(
        title: 'Polish Failed',
        message: state.extractionError!,
        retryLabel: 'Retry',
        onRetry: () async {
          String apiKey = '';
          try {
            apiKey =
                await ref
                    .read(settingsViewModelProvider.notifier)
                    .getApiKeyForProvider(widget.brief.provider) ??
                '';
          } catch (_) {}
          ref.read(cardGeneratorViewModelProvider.notifier).extractData(apiKey);
        },
      );
    }

    if (!hasData) {
      return EmptyState(
        icon: Icons.image_not_supported_rounded,
        title: 'Nothing to polish yet',
        description: 'Extraction returned no card data. Retry extraction or go back to Generate.',
        illustrationStyle: EmptyIllustrationStyle.kickoff,
        actionLabel: 'Back to Generate',
        onAction: () => context.go(RoutePaths.generate),
      );
    }

    return Column(
      children: [
        Expanded(
          child: Container(
            color: theme.colorScheme.surface,
            child: CardStage(
              boundaryKey: _boundaryKey,
              aspectRatio: state.selectedRatio.ratio,
              overlay: Stack(
                fit: StackFit.expand,
                children: [
                  if (state.showSafeZone)
                    SafeZoneGuide(
                      size: ExportSize.fromRatioName(state.selectedRatio.name),
                    ),
                  const Positioned(
                    top: 8,
                    right: 8,
                    child: IgnorePointer(child: _ContrastOverlay()),
                  ),
                  // Focal picking lives in the editor-only overlay layer:
                  // it captures canvas taps without entering the export.
                  if (state.isPickingFocalPoint &&
                      state.backgroundImage != null)
                    Positioned.fill(
                      child: FocalPickOverlay(
                        onPick: (point) => ref
                            .read(cardGeneratorViewModelProvider.notifier)
                            .setFocalPoint(point),
                        onCancel: () => ref
                            .read(cardGeneratorViewModelProvider.notifier)
                            .setPickingFocalPoint(false),
                      ),
                    ),
                ],
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CardBackgroundRenderer(state: state),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    child: CardCanvasDispatcher(
                      key: ValueKey(state.selectedTemplate),
                      cardData: state.cardData!,
                      config: CardConfig(
                        template: state.selectedTemplate,
                        surfaceMode: state.surfaceMode,
                        // One scrim floor for both systems: the preset step
                        // is raised when the sampled palette needs more.
                        scrimStep:
                            AutoScrim.requiredStep(state.extractedPalette)
                                    .index >
                                state.scrimStep.index
                            ? AutoScrim.requiredStep(state.extractedPalette)
                            : state.scrimStep,
                        duotoneStrength: state.duotoneStrength,
                        bandPosition: state.bandPosition,
                        backgroundType: state.backgroundType,
                        presetBackground: state.presetBackground,
                        fontSizeMultiplier: state.headlineScale,
                        overlayOpacity: AutoScrim.adjust(
                          state.scrimOpacity,
                          state.extractedPalette,
                        ),
                        showScrim: true,
                        scrimType: state.backgroundImage != null
                            ? ScrimType.dark
                            : (state.useVignette
                                  ? ScrimType.dark
                                  : ScrimType.minimal),
                        backgroundImagePath: state.backgroundImage?.path,
                        useAutoPalette: state.useAutoPalette,
                        colorPair: state.extractedPalette != null
                            ? [
                                state.extractedPalette!.first,
                                state.extractedPalette!.last,
                              ]
                            : (state.accentColor != null
                                  ? [
                                      state.accentColor!,
                                      state.accentColor!.withValues(alpha: 0.7),
                                    ]
                                  : const [
                                      Color(0xFF1A237E),
                                      Color(0xFF0D47A1),
                                    ]),
                        primaryFontFamilyName:
                            state.selectedFont == AppFont.classicSerif
                            ? 'Lora'
                            : state.selectedFont == AppFont.typewriter
                            ? 'Space Mono'
                            : 'Inter',
                        accentColor: state.accentColor,
                        badgeText: state.badgeText,
                        previewScale: state.previewScale,
                        imageOpacity: state.imageOpacity,
                        backgroundBlurRadius: state.backgroundBlurRadius,
                        textShadowRadius: state.textShadowRadius,
                        textShadowColor:
                            state.textShadowColor ?? const Color(0x80000000),
                        isGlowEnabled: state.isGlowEnabled,
                        brandName: state.brandName,
                        brandHandle: state.brandHandle,
                        showBrandFooter: state.showBrandFooter,
                        kitMode: state.kitMode,
                        isWatermarkEnabled: state.showWatermark,
                        watermarkPath: state.watermarkText,
                        imagePosition: state.imagePosition,
                        photoFilter: state.photoFilter,
                        exportSize: ExportSize.fromRatioName(
                          state.selectedRatio.name,
                        ),
                      ),
                    ),
                  ),
                  if (state.showGrainOverlay &&
                      state.surfaceMode != SurfaceMode.grain)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ShaderGrainOverlay(
                          strength: 0.06,
                          child: const SizedBox.shrink(),
                        ),
                      ),
                    ),
                  // Badge overlay as in original (badgeText)
                  if (state.badgeText != null && state.badgeText!.isNotEmpty)
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: (state.accentColor ?? Colors.redAccent),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          state.badgeText!,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                          ),
                        ),
                      ),
                    ),
                  if (state.isExtracting && hasData)
                    Positioned.fill(
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.6),
                        child: const Center(
                          child: Padding(
                            padding: EdgeInsets.all(AppSpacing.xl),
                            child: EnhancedLoadingCard(
                              stage: LoadingStage.polishing,
                              notice: 'Updating your card…',
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (state.showWatermark)
                    _WatermarkOverlay(
                      state: state,
                      onDragEnd: (offset) => ref
                          .read(cardGeneratorViewModelProvider.notifier)
                          .commitWatermarkOffset(offset),
                    ),
                ],
              ),
            ),
          ),
        ),

        // Undo / Redo controls above the dock
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              FilledButton.tonalIcon(
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: Text(
                  state.missingFields.isEmpty
                      ? 'Studio Deck'
                      : 'Deck (${state.missingFields.length})',
                ),
                onPressed: !hasData
                    ? null
                    : () => StudioDeckSheet.show(context),
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.filledTonal(
                icon: const Icon(Icons.undo_rounded, size: 20),
                tooltip: 'Undo',
                onPressed: state.canUndo
                    ? () {
                        Haptics.lightImpact();
                        ref
                            .read(cardGeneratorViewModelProvider.notifier)
                            .undo();
                      }
                    : null,
              ),
              const SizedBox(width: AppSpacing.sm),
              IconButton.filledTonal(
                icon: const Icon(Icons.redo_rounded, size: 20),
                tooltip: 'Redo',
                onPressed: state.canRedo
                    ? () {
                        Haptics.lightImpact();
                        ref
                            .read(cardGeneratorViewModelProvider.notifier)
                            .redo();
                      }
                    : null,
              ),
            ],
          ),
        ),
        // New PicsArt-style bottom tool dock
        const PicsartToolDock(),
      ],
    );
  }
}

class _WatermarkOverlay extends StatefulWidget {
  final dynamic state;
  final ValueChanged<Offset> onDragEnd;

  const _WatermarkOverlay({required this.state, required this.onDragEnd});

  @override
  State<_WatermarkOverlay> createState() => _WatermarkOverlayState();
}

class _WatermarkOverlayState extends State<_WatermarkOverlay> {
  bool _snappedX = false;
  bool _snappedY = false;
  bool _dragging = false;

  /// Drag is high-frequency (~60 fps). Keep it local so only this overlay
  /// repaints; the view model (and the rest of the studio) is updated once on
  /// drag end via [onDragEnd].
  late final ValueNotifier<Offset> _dragOffset;

  @override
  void initState() {
    super.initState();
    _dragOffset = ValueNotifier<Offset>(widget.state.watermarkOffset as Offset);
  }

  @override
  void didUpdateWidget(covariant _WatermarkOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final external = widget.state.watermarkOffset as Offset;
    if (!_dragging && external != _dragOffset.value) {
      _dragOffset.value = external;
    }
  }

  @override
  void dispose() {
    _dragOffset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final hasImage = state.watermarkImage != null;
    final hasText =
        state.watermarkText != null && state.watermarkText!.isNotEmpty;
    if (!hasImage && !hasText) return const SizedBox.shrink();

    final size = (state.watermarkSize as double).clamp(24.0, 160.0);

    Widget content;
    if (hasImage) {
      content = Image.file(
        state.watermarkImage!,
        width: size,
        height: size,
        fit: BoxFit.contain,
      );
    } else {
      final fontSize = (size / 6).clamp(8.0, 28.0);
      content = Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          state.watermarkText!,
          style: TextStyle(
            color: Colors.white,
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        return ValueListenableBuilder<Offset>(
          valueListenable: _dragOffset,
          builder: (context, offset, _) {
            final dx = offset.dx.clamp(0.05, 0.95);
            final dy = offset.dy.clamp(0.05, 0.95);

            return Stack(
              children: [
                // Visual Snap Guide Lines
                if (_snappedX)
                  Positioned(
                    left: dx * w,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 1.5,
                      color: Colors.amberAccent.withValues(alpha: 0.8),
                    ),
                  ),
                if (_snappedY)
                  Positioned(
                    top: dy * h,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 1.5,
                      color: Colors.amberAccent.withValues(alpha: 0.8),
                    ),
                  ),

                // Draggable Watermark Content
                Positioned(
                  left: dx * w - size / 2,
                  top: dy * h - size / 2,
                  child: GestureDetector(
                    onPanStart: (_) => _dragging = true,
                    onPanUpdate: (details) {
                      final rawDx = (dx * w + details.delta.dx) / w;
                      final rawDy = (dy * h + details.delta.dy) / h;

                      double newDx = rawDx.clamp(0.05, 0.95);
                      double newDy = rawDy.clamp(0.05, 0.95);
                      bool snapX = false;
                      bool snapY = false;

                      const snapThreshold = 0.025;
                      const anchors = [0.08, 0.5, 0.92];

                      for (final a in anchors) {
                        if ((rawDx - a).abs() < snapThreshold) {
                          newDx = a;
                          snapX = true;
                          break;
                        }
                      }
                      for (final a in anchors) {
                        if ((rawDy - a).abs() < snapThreshold) {
                          newDy = a;
                          snapY = true;
                          break;
                        }
                      }

                      if ((snapX && !_snappedX) || (snapY && !_snappedY)) {
                        Haptics.selectionClick();
                      }

                      setState(() {
                        _snappedX = snapX;
                        _snappedY = snapY;
                      });

                      _dragOffset.value = Offset(newDx, newDy);
                    },
                    onPanEnd: (_) {
                      _dragging = false;
                      setState(() {
                        _snappedX = false;
                        _snappedY = false;
                      });
                      widget.onDragEnd(_dragOffset.value);
                    },
                    onPanCancel: () => _dragging = false,
                    child: Opacity(opacity: 0.92, child: content),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ContrastOverlay extends ConsumerWidget {
  const _ContrastOverlay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Measure the dominant card text (white/ink) against the effective
    // background: sampled photo palette average when an image drives the
    // surface, otherwise the flat surface colour.
    final palette = ref.watch(
      cardGeneratorViewModelProvider.select((s) => s.extractedPalette),
    );
    final background = palette == null || palette.isEmpty
        ? CardTheme.surface0
        : AutoScrim.averageColor(palette);
    return ContrastBadge(foreground: Colors.white, background: background);
  }
}
