import 'package:flutter/material.dart' hide CardTheme;
import 'package:oreamnos/config/theme/card_fonts.dart';
import 'package:oreamnos/config/theme/card_scale.dart';
import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/config/theme/card_type.dart';

import 'card_template.dart';

enum BackgroundType { gradient, gallery, preset }

enum ImagePosition {
  background,
  splitLeft,
  splitRight,
  overlayTop,
  cutout,
  minimal,
  magazineBold,
  offsetCard,
  brutalist,
  floatWindow,
}

enum PhotoFilter { none, blackWhite, vintage, vibrant, highContrast, duotone }

enum ExportSize {
  square(1080, 1080),
  portrait(1080, 1350),
  story(1080, 1920),
  wide(1920, 1080),
  photo34(1080, 1440);

  const ExportSize(this.width, this.height);
  final int width;
  final int height;

  static ExportSize fromRatioName(String ratioName) {
    if (ratioName.contains('square')) return ExportSize.square;
    if (ratioName.contains('story')) return ExportSize.story;
    if (ratioName.contains('wide')) return ExportSize.wide;
    if (ratioName.contains('photo34')) return ExportSize.photo34;
    return ExportSize.portrait;
  }
}

enum PresetBackground { stadiumBlur, darkMesh, grassTexture }

enum ScrimType { dark, light, minimal, none, horizontal, reverseHorizontal }

/// Broadcast Minimal surface treatment. Photos are pre-harmonized with the
/// palette (duotone / banded) instead of being fought through stacked
/// opacity, scrim, blur and filter sliders.
enum SurfaceMode { solid, gradient, duotone, photoBand, grain }

/// Discrete scrim strength replacing the continuous scrim/overlay opacity
/// sliders. Only meaningful for photo-bearing surfaces (duotone/photoBand).
enum ScrimStep {
  soft,
  medium,
  strong;

  double get opacity => switch (this) {
    ScrimStep.soft => 0.35,
    ScrimStep.medium => 0.55,
    ScrimStep.strong => 0.75,
  };

  /// Maps a legacy continuous scrim opacity (0.3–0.75) onto a step.
  static ScrimStep fromLegacyOpacity(double value) {
    if (value < 0.45) return ScrimStep.soft;
    if (value < 0.65) return ScrimStep.medium;
    return ScrimStep.strong;
  }
}

/// Duotone strength steps, expressed as a lerp factor toward the full
/// gradient-map matrix (see `CardFilters.duotoneWithStrength`).
enum DuotoneStrength {
  soft,
  medium,
  strong;

  double get factor => switch (this) {
    DuotoneStrength.soft => 0.5,
    DuotoneStrength.medium => 0.75,
    DuotoneStrength.strong => 1.0,
  };
}

/// Position of the photo region in `SurfaceMode.photoBand`.
enum BandPosition { topBand, bottomBand, leftHalf, rightHalf }

class CardConfig {
  final CardTemplate template;
  final BackgroundType backgroundType;
  final List<Color> colorPair;
  final ExportSize exportSize;
  final String? backgroundImagePath;
  final PresetBackground? presetBackground;
  final ImagePosition imagePosition;
  final double imageOpacity;
  final bool showScrim;
  final ScrimType scrimType;
  final double fontSizeMultiplier;
  final double overlayOpacity;
  final String? primaryFontFamilyName;
  final Color? accentColor;
  final double backgroundBlurRadius;
  final String? watermarkPath;
  final double textShadowRadius;
  final Color textShadowColor;
  final bool isGlowEnabled;
  final PhotoFilter photoFilter;
  final double previewScale;
  final double watermarkSize;
  final bool isWatermarkEnabled;
  final String? badgeText;
  final bool useAutoPalette;
  final String? brandName;
  final String? brandHandle;
  final bool showBrandFooter;
  final KitMode kitMode;

  // Broadcast Minimal surface system. The legacy opacity/blur/filter/
  // position fields above are deprecated shims: they stay readable for old
  // snapshots and non-migrated renderers, but new code reads these.
  final SurfaceMode surfaceMode;
  final ScrimStep scrimStep;
  final DuotoneStrength duotoneStrength;
  final BandPosition bandPosition;

  /// User-supplied crest image (Brand Kit / ClubProfile). Null renders the
  /// deterministic monogram fallback in `CrestBadge`/`CardChrome`.
  final String? crestPath;

  const CardConfig({
    this.template = CardTemplate.detailedScoreboard,
    this.backgroundType = BackgroundType.gradient,
    this.colorPair = const [Color(0xFF1A237E), Color(0xFF0D47A1)],
    this.exportSize = ExportSize.portrait,
    this.backgroundImagePath,
    this.presetBackground,
    this.imagePosition = ImagePosition.background,
    this.imageOpacity = 1.0,
    this.showScrim = true,
    this.scrimType = ScrimType.dark,
    this.fontSizeMultiplier = 1.0,
    this.overlayOpacity = 0.6,
    this.primaryFontFamilyName,
    this.accentColor,
    this.backgroundBlurRadius = 0,
    this.watermarkPath,
    this.textShadowRadius = 0,
    this.textShadowColor = const Color(0x80000000),
    this.isGlowEnabled = false,
    this.photoFilter = PhotoFilter.none,
    this.previewScale = 1.0,
    this.watermarkSize = 60,
    this.isWatermarkEnabled = true,
    this.badgeText,
    this.useAutoPalette = false,
    this.brandName,
    this.brandHandle,
    this.showBrandFooter = true,
    this.kitMode = KitMode.home,
    this.surfaceMode = SurfaceMode.solid,
    this.scrimStep = ScrimStep.medium,
    this.duotoneStrength = DuotoneStrength.medium,
    this.bandPosition = BandPosition.topBand,
    this.crestPath,
  });

  /// Legacy → SurfaceMode migration, applied when a picked image lands:
  /// an explicit duotone filter keeps its intent, any other photo becomes
  /// a structured band. (Opacity is deliberately *not* consulted — it was
  /// often lowered over gradients with no photo intent.)
  static SurfaceMode migrateSurfaceMode({
    required bool hasImage,
    required PhotoFilter photoFilter,
  }) {
    if (!hasImage) return SurfaceMode.solid;
    return photoFilter == PhotoFilter.duotone
        ? SurfaceMode.duotone
        : SurfaceMode.photoBand;
  }

  /// Legacy `ImagePosition` → band preset mapping for migrated photos.
  static BandPosition bandForImagePosition(ImagePosition position) {
    return switch (position) {
      ImagePosition.splitLeft => BandPosition.leftHalf,
      ImagePosition.splitRight => BandPosition.rightHalf,
      ImagePosition.overlayTop => BandPosition.topBand,
      _ => BandPosition.topBand,
    };
  }

  /// Dynamic aspect ratio scale factor for Magic Resize.
  /// The math lives in [CardScale] so every renderer shares one scale.
  double get aspectRatioScale => CardScale.ratioScale(exportSize);

  /// Semantic colour tokens derived from the selected team colours.
  CardTheme get theme => CardTheme.from(
    colorPair: colorPair,
    kitMode: kitMode,
    accentOverride: accentColor,
  );

  TextStyle font({
    required double fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    Color? color,
    double? height,
    double? letterSpacing,
    List<Shadow>? shadows,
    bool applyMultiplier = true,
  }) {
    final scaledSize = applyMultiplier
        ? fontSize * fontSizeMultiplier * aspectRatioScale
        : fontSize;
    // The two largest tiers always use the bundled hero face; smaller tiers
    // respect the user's bundled font choice.
    final family = scaledSize >= 44
        ? CardFonts.display
        : (primaryFontFamilyName ?? CardFonts.text);
    return CardFonts.getFont(
      family,
      fontSize: scaledSize,
      fontWeight: fontWeight,
      fontStyle: fontStyle,
      color: color ?? Colors.white,
      height: height,
      letterSpacing: letterSpacing,
      shadows:
          shadows ??
          (textShadowRadius > 0
              ? [
                  Shadow(
                    color: textShadowColor,
                    blurRadius: textShadowRadius,
                    offset: isGlowEnabled ? Offset.zero : const Offset(2, 2),
                  ),
                ]
              : null),
    ).copyWith(fontFeatures: CardType.tabular);
  }

  CardConfig copyWith({
    CardTemplate? template,
    BackgroundType? backgroundType,
    List<Color>? colorPair,
    ExportSize? exportSize,
    String? backgroundImagePath,
    PresetBackground? presetBackground,
    ImagePosition? imagePosition,
    double? imageOpacity,
    bool? showScrim,
    ScrimType? scrimType,
    double? fontSizeMultiplier,
    double? overlayOpacity,
    String? primaryFontFamilyName,
    Color? accentColor,
    double? backgroundBlurRadius,
    String? watermarkPath,
    double? textShadowRadius,
    Color? textShadowColor,
    bool? isGlowEnabled,
    PhotoFilter? photoFilter,
    double? previewScale,
    double? watermarkSize,
    bool? isWatermarkEnabled,
    String? badgeText,
    bool? useAutoPalette,
    String? brandName,
    String? brandHandle,
    bool? showBrandFooter,
    KitMode? kitMode,
    SurfaceMode? surfaceMode,
    ScrimStep? scrimStep,
    DuotoneStrength? duotoneStrength,
    BandPosition? bandPosition,
    String? crestPath,
  }) {
    return CardConfig(
      template: template ?? this.template,
      backgroundType: backgroundType ?? this.backgroundType,
      colorPair: colorPair ?? this.colorPair,
      exportSize: exportSize ?? this.exportSize,
      backgroundImagePath: backgroundImagePath ?? this.backgroundImagePath,
      presetBackground: presetBackground ?? this.presetBackground,
      imagePosition: imagePosition ?? this.imagePosition,
      imageOpacity: imageOpacity ?? this.imageOpacity,
      showScrim: showScrim ?? this.showScrim,
      scrimType: scrimType ?? this.scrimType,
      fontSizeMultiplier: fontSizeMultiplier ?? this.fontSizeMultiplier,
      overlayOpacity: overlayOpacity ?? this.overlayOpacity,
      primaryFontFamilyName:
          primaryFontFamilyName ?? this.primaryFontFamilyName,
      accentColor: accentColor ?? this.accentColor,
      backgroundBlurRadius: backgroundBlurRadius ?? this.backgroundBlurRadius,
      watermarkPath: watermarkPath ?? this.watermarkPath,
      textShadowRadius: textShadowRadius ?? this.textShadowRadius,
      textShadowColor: textShadowColor ?? this.textShadowColor,
      isGlowEnabled: isGlowEnabled ?? this.isGlowEnabled,
      photoFilter: photoFilter ?? this.photoFilter,
      previewScale: previewScale ?? this.previewScale,
      watermarkSize: watermarkSize ?? this.watermarkSize,
      isWatermarkEnabled: isWatermarkEnabled ?? this.isWatermarkEnabled,
      badgeText: badgeText ?? this.badgeText,
      useAutoPalette: useAutoPalette ?? this.useAutoPalette,
      brandName: brandName ?? this.brandName,
      brandHandle: brandHandle ?? this.brandHandle,
      showBrandFooter: showBrandFooter ?? this.showBrandFooter,
      kitMode: kitMode ?? this.kitMode,
      surfaceMode: surfaceMode ?? this.surfaceMode,
      scrimStep: scrimStep ?? this.scrimStep,
      duotoneStrength: duotoneStrength ?? this.duotoneStrength,
      bandPosition: bandPosition ?? this.bandPosition,
      crestPath: crestPath ?? this.crestPath,
    );
  }

  // Helpers for clearing nullable fields
  CardConfig clearBackgroundImage() => copyWith(backgroundImagePath: null);
  CardConfig clearWatermark() => copyWith(watermarkPath: null);
}
