import 'dart:ui' as dart_ui;

import 'package:flutter/material.dart' hide CardTheme;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:oreamnos/config/theme/card_filters.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/domain/models/card_config.dart';
import 'package:oreamnos/domain/services/giant_text_source.dart';

import '../view_models/card_generator_state.dart';
import '../view_models/card_generator_view_model.dart';
import 'primitives/giant_text_behind.dart';

/// Renders the card background including preset gradients, custom images,
/// photo filters, opacity, blur, and positioning.
class CardBackgroundRenderer extends StatefulWidget {
  final CardGeneratorState state;

  const CardBackgroundRenderer({super.key, required this.state});

  @override
  State<CardBackgroundRenderer> createState() => _CardBackgroundRendererState();
}

class _CardBackgroundRendererState extends State<CardBackgroundRenderer> {
  late final TransformationController _cropController;
  bool _interacting = false;

  static Matrix4 _matrixFromStored(List<double>? stored) =>
      stored != null && stored.length == 16
      ? Matrix4.fromList(stored)
      : Matrix4.identity();

  static bool _sameMatrix(Matrix4 a, Matrix4 b) {
    final as = a.storage;
    final bs = b.storage;
    for (var i = 0; i < 16; i++) {
      if ((as[i] - bs[i]).abs() > 1e-6) return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _cropController = TransformationController(
      _matrixFromStored(widget.state.cropMatrix),
    );
  }

  @override
  void dispose() {
    _cropController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(CardBackgroundRenderer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_interacting) return;
    final incoming = _matrixFromStored(widget.state.cropMatrix);
    if (!_sameMatrix(incoming, _cropController.value)) {
      _cropController.value = incoming;
    }
  }

  CardGeneratorViewModel? _tryVm() {
    try {
      return ProviderScope.containerOf(context)
          .read(cardGeneratorViewModelProvider.notifier);
    } catch (_) {
      // No ProviderScope ancestor (isolated previews/tests) — crop is
      // simply not persisted there.
      return null;
    }
  }

  void _saveCrop() {
    if (!mounted) return;
    _tryVm()?.setCropTransform(
      List<double>.from(_cropController.value.storage),
    );
  }

  /// Double-tap on the photo (not on canvas text, which sits above this
  /// layer and keeps its own double-tap-to-edit) resets crop + focal.
  void _resetCrop() {
    if (widget.state.cropMatrix == null && widget.state.focalPoint == null) {
      return;
    }
    _cropController.value = Matrix4.identity();
    _tryVm()?.resetCrop();
  }

  Widget _cropViewer({required Widget child}) {
    return InteractiveViewer(
      boundaryMargin: const EdgeInsets.all(double.infinity),
      minScale: 0.5,
      maxScale: 4.0,
      transformationController: _cropController,
      onInteractionStart: (_) => _interacting = true,
      onInteractionEnd: (_) {
        _interacting = false;
        _saveCrop();
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // Broadcast Minimal: the surface mode owns photo treatment.
    // - solid/grain: no photo layer (BroadcastBackground paints the flat
    //   surface; grain mode adds fixed grain there). The auto halftone /
    //   always-on grain of the legacy stack are retired from defaults.
    // - duotone: full-bleed gradient-map photo at the chosen strength.
    // - photoBand: photo confined to a band region, pan/zoom crop kept.
    // - gradient: legacy position/filter/opacity/blur composition.
    if (state.backgroundImage != null) {
      final photo = switch (state.surfaceMode) {
        SurfaceMode.solid || SurfaceMode.grain => const SizedBox.shrink(),
        SurfaceMode.duotone => _buildDuotone(state),
        SurfaceMode.photoBand => _buildBand(state),
        SurfaceMode.gradient => buildBackgroundByPosition(state),
      };
      // Contextual double-tap: text elements render above this layer in
      // the screen stack, so their double-tap-to-edit wins on text; a
      // double-tap anywhere else on the photo resets crop/focal here.
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onDoubleTap: _resetCrop,
        child: photo,
      );
    }
    if (state.backgroundType == BackgroundType.preset &&
        state.surfaceMode == SurfaceMode.gradient &&
        state.presetBackground != null) {
      return Container(
        decoration: BoxDecoration(
          gradient: presetGradient(state.presetBackground!),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _photoImage(CardGeneratorState state, {PhotoFilter? filter}) {
    return applyPhotoFilter(
      filter ?? state.photoFilter,
      Image.file(
        state.backgroundImage!,
        fit: BoxFit.cover,
        alignment: state.focalAlignment,
        cacheWidth: 2048,
      ),
    );
  }

  Widget _buildDuotone(CardGeneratorState state) {
    final palette =
        state.extractedPalette ??
        (state.accentColor != null
            ? [state.accentColor!, state.accentColor!]
            : const [Color(0xFF1A237E), Color(0xFF0D47A1)]);
    final theme = CardTheme.from(
      colorPair: palette,
      accentOverride: state.accentColor,
    );
    final img = ColorFiltered(
      colorFilter: ColorFilter.matrix(
        CardFilters.duotoneWithStrength(
          CardTheme.surface0,
          theme.accent,
          state.duotoneStrength.factor,
        ),
      ),
      child: _photoImage(state, filter: PhotoFilter.none),
    );
    return _cropViewer(child: img);
  }

  Widget _buildBand(CardGeneratorState state) {
    // Pan/zoom crop is preserved, but clipped inside the band region.
    final interactive = _cropViewer(child: _photoImage(state));
    // The band edge always dissolves into surface0 instead of hard-cropping.
    Widget edge(LinearGradient gradient) => Positioned.fill(
      child: IgnorePointer(
        child: DecoratedBox(decoration: BoxDecoration(gradient: gradient)),
      ),
    );
    Widget banded(LinearGradient gradient) =>
        Stack(fit: StackFit.expand, children: [interactive, edge(gradient)]);
    const fade = CardTheme.surface0;
    return switch (state.bandPosition) {
      BandPosition.topBand => Align(
        alignment: Alignment.topCenter,
        child: FractionallySizedBox(
          widthFactor: 1,
          heightFactor: 0.38,
          child: banded(
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.55, 1],
              colors: [Colors.transparent, fade],
            ),
          ),
        ),
      ),
      BandPosition.bottomBand => Align(
        alignment: Alignment.bottomCenter,
        child: FractionallySizedBox(
          widthFactor: 1,
          heightFactor: 0.38,
          child: banded(
            const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              stops: [0.55, 1],
              colors: [Colors.transparent, fade],
            ),
          ),
        ),
      ),
      BandPosition.leftHalf => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: 0.5,
          heightFactor: 1,
          child: banded(
            const LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: [0.6, 1],
              colors: [Colors.transparent, fade],
            ),
          ),
        ),
      ),
      BandPosition.rightHalf => Align(
        alignment: Alignment.centerRight,
        child: FractionallySizedBox(
          widthFactor: 0.5,
          heightFactor: 1,
          child: banded(
            const LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              stops: [0.6, 1],
              colors: [Colors.transparent, fade],
            ),
          ),
        ),
      ),
    };
  }

  static LinearGradient presetGradient(PresetBackground preset) {
    return switch (preset) {
      PresetBackground.stadiumBlur => const LinearGradient(
        colors: [Color(0xFF0F172A), Color(0xFF334155)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      PresetBackground.darkMesh => const LinearGradient(
        colors: [Color(0xFF111827), Color(0xFF1F2937)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ),
      PresetBackground.grassTexture => const LinearGradient(
        colors: [Color(0xFF14532D), Color(0xFF22C55E)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    };
  }

  Widget buildBackgroundByPosition(CardGeneratorState state) {
    final img = wrapWithOpacityAndBlur(
      opacity: state.imageOpacity,
      blur: state.backgroundBlurRadius,
      child: applyPhotoFilter(
        state.photoFilter,
        // 2048 px covers the largest export (1080x1920 at ~2.84x) at 1:1,
        // while avoiding a ~48 MB full-resolution RGBA decode of a 12 MP
        // photo. The blur below also gets proportionally cheaper.
        Image.file(
          state.backgroundImage!,
          fit: BoxFit.cover,
          alignment: state.focalAlignment,
          cacheWidth: 2048,
        ),
      ),
    );

    switch (state.imagePosition) {
      case ImagePosition.splitLeft:
        return Row(
          children: [
            Expanded(child: _cropViewer(child: img)),
            const Expanded(child: SizedBox.shrink()),
          ],
        );
      case ImagePosition.splitRight:
        return Row(
          children: [
            const Expanded(child: SizedBox.shrink()),
            Expanded(child: _cropViewer(child: img)),
          ],
        );
      case ImagePosition.overlayTop:
        return Column(
          children: [
            SizedBox(
              height: 140,
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
                child: img,
              ),
            ),
            const Expanded(child: SizedBox.shrink()),
          ],
        );
      case ImagePosition.minimal:
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(width: 200, height: 200, child: img),
            ),
          ),
        );
      case ImagePosition.cutout:
        final cutout = Center(
          child: Padding(padding: const EdgeInsets.all(16), child: img),
        );
        final giantText = GiantTextSource.forCardData(state.cardData);
        if (giantText == null) return cutout;
        return GiantTextBehind(text: giantText, child: cutout);
      case ImagePosition.magazineBold:
        return Padding(
          padding: const EdgeInsets.all(12),
          child: ClipRRect(borderRadius: BorderRadius.circular(8), child: img),
        );
      case ImagePosition.offsetCard:
        return Align(
          alignment: const Alignment(0.2, -0.2),
          child: FractionallySizedBox(
            widthFactor: 0.9,
            heightFactor: 0.85,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: img,
            ),
          ),
        );
      case ImagePosition.brutalist:
        return Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white24, width: 2),
          ),
          child: img,
        );
      case ImagePosition.floatWindow:
        return Align(
          alignment: Alignment.bottomRight,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(width: 140, height: 140, child: img),
            ),
          ),
        );
      case ImagePosition.background:
        return _cropViewer(child: img);
    }
  }

  Widget wrapWithOpacityAndBlur({
    required double opacity,
    required double blur,
    required Widget child,
  }) {
    Widget w = child;
    if (opacity < 0.99) {
      w = Opacity(opacity: opacity, child: w);
    }
    if (blur > 0.1) {
      w = ImageFiltered(
        imageFilter: dart_ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: w,
      );
    }
    return w;
  }

  Widget applyPhotoFilter(PhotoFilter filter, Widget child) {
    switch (filter) {
      case PhotoFilter.vibrant:
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            1.4,
            -0.2,
            -0.2,
            0,
            0,
            -0.2,
            1.4,
            -0.2,
            0,
            0,
            -0.2,
            -0.2,
            1.4,
            0,
            0,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: child,
        );
      case PhotoFilter.highContrast:
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            1.5,
            0,
            0,
            0,
            -20,
            0,
            1.5,
            0,
            0,
            -20,
            0,
            0,
            1.5,
            0,
            -20,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: child,
        );
      case PhotoFilter.blackWhite:
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.2126,
            0.7152,
            0.0722,
            0,
            0,
            0.2126,
            0.7152,
            0.0722,
            0,
            0,
            0.2126,
            0.7152,
            0.0722,
            0,
            0,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: child,
        );
      case PhotoFilter.vintage:
        return ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            0.393,
            0.769,
            0.189,
            0,
            0,
            0.349,
            0.686,
            0.168,
            0,
            0,
            0.272,
            0.534,
            0.131,
            0,
            0,
            0,
            0,
            0,
            1,
            0,
          ]),
          child: child,
        );
      case PhotoFilter.duotone:
        final palette =
            widget.state.extractedPalette ??
            (widget.state.accentColor != null
                ? [widget.state.accentColor!, widget.state.accentColor!]
                : const [Color(0xFF1A237E), Color(0xFF0D47A1)]);
        final theme = CardTheme.from(
          colorPair: palette,
          accentOverride: widget.state.accentColor,
        );
        return ColorFiltered(
          colorFilter: ColorFilter.matrix(
            CardFilters.duotone(theme.bg, theme.accent),
          ),
          child: child,
        );
      case PhotoFilter.none:
        return child;
    }
  }
}
