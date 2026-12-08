import 'dart:io';

import 'package:flutter/material.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

import 'package:oreamnos/config/theme/card_theme.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/models/card_data.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/card_config_snapshot.dart';
import 'package:oreamnos/domain/models/card_config.dart';

import 'card_generator_view_model.dart'; // For CardRatio and AppFont enums

part 'card_generator_state.freezed.dart';

@freezed
abstract class CardGeneratorState with _$CardGeneratorState {
  const CardGeneratorState._();

  const factory CardGeneratorState({
    CardBrief? brief,
    CardData? cardData,
    @Default(false) bool isExtracting,
    String? extractionError,

    @Default(CardTemplate.breakingNews) CardTemplate selectedTemplate,
    @Default(CardRatio.portrait45) CardRatio selectedRatio,
    @Default(AppFont.defaultFont) AppFont selectedFont,
    @Default(1.0) double headlineScale,
    @Default(ImagePosition.background) ImagePosition imagePosition,
    @Default(PhotoFilter.none) PhotoFilter photoFilter,
    @Default(true) bool templateCompact,

    String? activePanel,
    String? focusedField,

    File? backgroundImage,
    @Default(0.55) double scrimOpacity,
    @Default(false) bool showSafeZone,
    @Default(false) bool useVignette,
    @Default(false) bool showGrainOverlay,
    @Default(false) bool useAutoPalette,
    List<Color>? extractedPalette,
    List<double>? cropMatrix,

    /// Normalized (0..1, 0..1) photo focal point the background composition
    /// anchors on. Null = centre. Snapshotted with the crop so undo
    /// restores framing exactly.
    Offset? focalPoint,

    /// Ephemeral: the user tapped "Set focal point" and the next photo tap
    /// on the canvas sets [focalPoint]. Never snapshotted.
    @Default(false) bool isPickingFocalPoint,

    @Default({}) Set<String> rewritingFields,
    String? rewriteError,
    @Default({}) Set<String> missingFields,

    /// Field keys the user locked in Studio Deck. Locked fields are
    /// preserved by AI Rewrite All and skipped by gap-fill. Session-only.
    @Default({}) Set<String> lockedFields,

    /// Field keys whose canvas text is currently trimmed (does not fit even
    /// at the minimum font size). Ephemeral feedback recomputed on render —
    /// deliberately NOT snapshotted (like lockedFields).
    @Default({}) Set<String> trimmedFields,

    /// True when the current card came from a local OCR handoff. The screen
    /// skips its normal AI auto-initialize once so the draft survives route
    /// entry.
    @Default(false) bool ocrSeeded,
    @Default({}) Set<String> ocrLowConfidenceKeys,
    String? ocrNotice,

    String? watermarkText,
    @Default(false) bool showWatermark,
    File? watermarkImage,
    @Default(60.0) double watermarkSize,
    @Default(Offset(0.85, 0.9)) Offset watermarkOffset,
    String? brandName,
    String? brandHandle,
    @Default(true) bool showBrandFooter,
    @Default(KitMode.home) KitMode kitMode,

    // Broadcast Minimal surface system (see SurfaceMode in card_config).
    // Legacy opacity/blur/filter fields below stay as deprecated shims.
    @Default(SurfaceMode.solid) SurfaceMode surfaceMode,
    @Default(ScrimStep.medium) ScrimStep scrimStep,
    @Default(DuotoneStrength.medium) DuotoneStrength duotoneStrength,
    @Default(BandPosition.topBand) BandPosition bandPosition,

    @Default(1.0) double imageOpacity,
    @Default(0.0) double backgroundBlurRadius,
    String? badgeText,
    Color? accentColor,
    @Default(1.0) double previewScale,
    @Default(BackgroundType.gradient) BackgroundType backgroundType,
    PresetBackground? presetBackground,
    @Default(0.0) double textShadowRadius,
    Color? textShadowColor,
    @Default(false) bool isGlowEnabled,

    @Default(Offset(0.5, 0.2)) Offset headlineOffset,
    @Default(Offset(0.5, 0.5)) Offset subtextOffset,
    @Default(Offset(0.5, 0.8)) Offset microStatOffset,

    @Default([]) List<CardConfigSnapshot> undoStack,
    @Default([]) List<CardConfigSnapshot> redoStack,
  }) = _CardGeneratorState;

  bool get hasBrief => brief != null && !brief!.isEmpty;
  bool get hasImage => backgroundImage != null;
  bool get hasWatermarkImage => watermarkImage != null;
  bool get canUndo => undoStack.isNotEmpty;
  bool get canRedo => redoStack.isNotEmpty;

  /// [focalPoint] as a widget [Alignment] (-1..1); centre when unset.
  Alignment get focalAlignment => focalPoint == null
      ? Alignment.center
      : Alignment(focalPoint!.dx * 2 - 1, focalPoint!.dy * 2 - 1);

  bool isRewriting(String field) => rewritingFields.contains(field);
  bool isLocked(String field) => lockedFields.contains(field);
  bool isTrimmed(String field) => trimmedFields.contains(field);

  CardConfigSnapshot toSnapshot() {
    return CardConfigSnapshot(
      cardData: cardData,
      selectedTemplate: selectedTemplate,
      selectedRatio: selectedRatio,
      selectedFont: selectedFont,
      scrimOpacity: scrimOpacity,
      useVignette: useVignette,
      showGrainOverlay: showGrainOverlay,
      headlineScale: headlineScale,
      templateCompact: templateCompact,
      backgroundImage: backgroundImage,
      useAutoPalette: useAutoPalette,
      extractedPalette: extractedPalette,
      cropMatrix: cropMatrix,
      focalPoint: focalPoint,
      watermarkText: watermarkText,
      showWatermark: showWatermark,
      watermarkImage: watermarkImage,
      watermarkSize: watermarkSize,
      watermarkOffset: watermarkOffset,
      brandName: brandName,
      brandHandle: brandHandle,
      showBrandFooter: showBrandFooter,
      surfaceMode: surfaceMode,
      scrimStep: scrimStep,
      duotoneStrength: duotoneStrength,
      bandPosition: bandPosition,
      imagePosition: imagePosition,
      photoFilter: photoFilter,
      imageOpacity: imageOpacity,
      backgroundBlurRadius: backgroundBlurRadius,
      badgeText: badgeText,
      accentColor: accentColor,
      previewScale: previewScale,
      backgroundType: backgroundType,
      presetBackground: presetBackground,
      textShadowRadius: textShadowRadius,
      textShadowColor: textShadowColor,
      isGlowEnabled: isGlowEnabled,
      headlineOffset: headlineOffset,
      subtextOffset: subtextOffset,
      microStatOffset: microStatOffset,
    );
  }
}
