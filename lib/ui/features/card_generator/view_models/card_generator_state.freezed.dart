// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'card_generator_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$CardGeneratorState {

 CardBrief? get brief; CardData? get cardData; bool get isExtracting; String? get extractionError; CardTemplate get selectedTemplate; CardRatio get selectedRatio; AppFont get selectedFont; double get headlineScale; ImagePosition get imagePosition; PhotoFilter get photoFilter; bool get templateCompact; String? get activePanel; String? get focusedField; File? get backgroundImage; double get scrimOpacity; bool get showSafeZone; bool get useVignette; bool get showGrainOverlay; bool get useAutoPalette; List<Color>? get extractedPalette; List<double>? get cropMatrix;/// Normalized (0..1, 0..1) photo focal point the background composition
/// anchors on. Null = centre. Snapshotted with the crop so undo
/// restores framing exactly.
 Offset? get focalPoint;/// Ephemeral: the user tapped "Set focal point" and the next photo tap
/// on the canvas sets [focalPoint]. Never snapshotted.
 bool get isPickingFocalPoint; Set<String> get rewritingFields; String? get rewriteError; Set<String> get missingFields;/// Field keys the user locked in Studio Deck. Locked fields are
/// preserved by AI Rewrite All and skipped by gap-fill. Session-only.
 Set<String> get lockedFields;/// Field keys whose canvas text is currently trimmed (does not fit even
/// at the minimum font size). Ephemeral feedback recomputed on render —
/// deliberately NOT snapshotted (like lockedFields).
 Set<String> get trimmedFields;/// True when the current card came from a local OCR handoff. The screen
/// skips its normal AI auto-initialize once so the draft survives route
/// entry.
 bool get ocrSeeded; Set<String> get ocrLowConfidenceKeys; String? get ocrNotice; String? get watermarkText; bool get showWatermark; File? get watermarkImage; double get watermarkSize; Offset get watermarkOffset; String? get brandName; String? get brandHandle; bool get showBrandFooter; KitMode get kitMode; SurfaceMode get surfaceMode; ScrimStep get scrimStep; DuotoneStrength get duotoneStrength; BandPosition get bandPosition; double get imageOpacity; double get backgroundBlurRadius; String? get badgeText; Color? get accentColor; double get previewScale; BackgroundType get backgroundType; PresetBackground? get presetBackground; double get textShadowRadius; Color? get textShadowColor; bool get isGlowEnabled; Offset get headlineOffset; Offset get subtextOffset; Offset get microStatOffset; List<CardConfigSnapshot> get undoStack; List<CardConfigSnapshot> get redoStack;
/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CardGeneratorStateCopyWith<CardGeneratorState> get copyWith => _$CardGeneratorStateCopyWithImpl<CardGeneratorState>(this as CardGeneratorState, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CardGeneratorState&&(identical(other.brief, brief) || other.brief == brief)&&(identical(other.cardData, cardData) || other.cardData == cardData)&&(identical(other.isExtracting, isExtracting) || other.isExtracting == isExtracting)&&(identical(other.extractionError, extractionError) || other.extractionError == extractionError)&&(identical(other.selectedTemplate, selectedTemplate) || other.selectedTemplate == selectedTemplate)&&(identical(other.selectedRatio, selectedRatio) || other.selectedRatio == selectedRatio)&&(identical(other.selectedFont, selectedFont) || other.selectedFont == selectedFont)&&(identical(other.headlineScale, headlineScale) || other.headlineScale == headlineScale)&&(identical(other.imagePosition, imagePosition) || other.imagePosition == imagePosition)&&(identical(other.photoFilter, photoFilter) || other.photoFilter == photoFilter)&&(identical(other.templateCompact, templateCompact) || other.templateCompact == templateCompact)&&(identical(other.activePanel, activePanel) || other.activePanel == activePanel)&&(identical(other.focusedField, focusedField) || other.focusedField == focusedField)&&(identical(other.backgroundImage, backgroundImage) || other.backgroundImage == backgroundImage)&&(identical(other.scrimOpacity, scrimOpacity) || other.scrimOpacity == scrimOpacity)&&(identical(other.showSafeZone, showSafeZone) || other.showSafeZone == showSafeZone)&&(identical(other.useVignette, useVignette) || other.useVignette == useVignette)&&(identical(other.showGrainOverlay, showGrainOverlay) || other.showGrainOverlay == showGrainOverlay)&&(identical(other.useAutoPalette, useAutoPalette) || other.useAutoPalette == useAutoPalette)&&const DeepCollectionEquality().equals(other.extractedPalette, extractedPalette)&&const DeepCollectionEquality().equals(other.cropMatrix, cropMatrix)&&(identical(other.focalPoint, focalPoint) || other.focalPoint == focalPoint)&&(identical(other.isPickingFocalPoint, isPickingFocalPoint) || other.isPickingFocalPoint == isPickingFocalPoint)&&const DeepCollectionEquality().equals(other.rewritingFields, rewritingFields)&&(identical(other.rewriteError, rewriteError) || other.rewriteError == rewriteError)&&const DeepCollectionEquality().equals(other.missingFields, missingFields)&&const DeepCollectionEquality().equals(other.lockedFields, lockedFields)&&const DeepCollectionEquality().equals(other.trimmedFields, trimmedFields)&&(identical(other.ocrSeeded, ocrSeeded) || other.ocrSeeded == ocrSeeded)&&const DeepCollectionEquality().equals(other.ocrLowConfidenceKeys, ocrLowConfidenceKeys)&&(identical(other.ocrNotice, ocrNotice) || other.ocrNotice == ocrNotice)&&(identical(other.watermarkText, watermarkText) || other.watermarkText == watermarkText)&&(identical(other.showWatermark, showWatermark) || other.showWatermark == showWatermark)&&(identical(other.watermarkImage, watermarkImage) || other.watermarkImage == watermarkImage)&&(identical(other.watermarkSize, watermarkSize) || other.watermarkSize == watermarkSize)&&(identical(other.watermarkOffset, watermarkOffset) || other.watermarkOffset == watermarkOffset)&&(identical(other.brandName, brandName) || other.brandName == brandName)&&(identical(other.brandHandle, brandHandle) || other.brandHandle == brandHandle)&&(identical(other.showBrandFooter, showBrandFooter) || other.showBrandFooter == showBrandFooter)&&(identical(other.kitMode, kitMode) || other.kitMode == kitMode)&&(identical(other.surfaceMode, surfaceMode) || other.surfaceMode == surfaceMode)&&(identical(other.scrimStep, scrimStep) || other.scrimStep == scrimStep)&&(identical(other.duotoneStrength, duotoneStrength) || other.duotoneStrength == duotoneStrength)&&(identical(other.bandPosition, bandPosition) || other.bandPosition == bandPosition)&&(identical(other.imageOpacity, imageOpacity) || other.imageOpacity == imageOpacity)&&(identical(other.backgroundBlurRadius, backgroundBlurRadius) || other.backgroundBlurRadius == backgroundBlurRadius)&&(identical(other.badgeText, badgeText) || other.badgeText == badgeText)&&(identical(other.accentColor, accentColor) || other.accentColor == accentColor)&&(identical(other.previewScale, previewScale) || other.previewScale == previewScale)&&(identical(other.backgroundType, backgroundType) || other.backgroundType == backgroundType)&&(identical(other.presetBackground, presetBackground) || other.presetBackground == presetBackground)&&(identical(other.textShadowRadius, textShadowRadius) || other.textShadowRadius == textShadowRadius)&&(identical(other.textShadowColor, textShadowColor) || other.textShadowColor == textShadowColor)&&(identical(other.isGlowEnabled, isGlowEnabled) || other.isGlowEnabled == isGlowEnabled)&&(identical(other.headlineOffset, headlineOffset) || other.headlineOffset == headlineOffset)&&(identical(other.subtextOffset, subtextOffset) || other.subtextOffset == subtextOffset)&&(identical(other.microStatOffset, microStatOffset) || other.microStatOffset == microStatOffset)&&const DeepCollectionEquality().equals(other.undoStack, undoStack)&&const DeepCollectionEquality().equals(other.redoStack, redoStack));
}


@override
int get hashCode => Object.hashAll([runtimeType,brief,cardData,isExtracting,extractionError,selectedTemplate,selectedRatio,selectedFont,headlineScale,imagePosition,photoFilter,templateCompact,activePanel,focusedField,backgroundImage,scrimOpacity,showSafeZone,useVignette,showGrainOverlay,useAutoPalette,const DeepCollectionEquality().hash(extractedPalette),const DeepCollectionEquality().hash(cropMatrix),focalPoint,isPickingFocalPoint,const DeepCollectionEquality().hash(rewritingFields),rewriteError,const DeepCollectionEquality().hash(missingFields),const DeepCollectionEquality().hash(lockedFields),const DeepCollectionEquality().hash(trimmedFields),ocrSeeded,const DeepCollectionEquality().hash(ocrLowConfidenceKeys),ocrNotice,watermarkText,showWatermark,watermarkImage,watermarkSize,watermarkOffset,brandName,brandHandle,showBrandFooter,kitMode,surfaceMode,scrimStep,duotoneStrength,bandPosition,imageOpacity,backgroundBlurRadius,badgeText,accentColor,previewScale,backgroundType,presetBackground,textShadowRadius,textShadowColor,isGlowEnabled,headlineOffset,subtextOffset,microStatOffset,const DeepCollectionEquality().hash(undoStack),const DeepCollectionEquality().hash(redoStack)]);

@override
String toString() {
  return 'CardGeneratorState(brief: $brief, cardData: $cardData, isExtracting: $isExtracting, extractionError: $extractionError, selectedTemplate: $selectedTemplate, selectedRatio: $selectedRatio, selectedFont: $selectedFont, headlineScale: $headlineScale, imagePosition: $imagePosition, photoFilter: $photoFilter, templateCompact: $templateCompact, activePanel: $activePanel, focusedField: $focusedField, backgroundImage: $backgroundImage, scrimOpacity: $scrimOpacity, showSafeZone: $showSafeZone, useVignette: $useVignette, showGrainOverlay: $showGrainOverlay, useAutoPalette: $useAutoPalette, extractedPalette: $extractedPalette, cropMatrix: $cropMatrix, focalPoint: $focalPoint, isPickingFocalPoint: $isPickingFocalPoint, rewritingFields: $rewritingFields, rewriteError: $rewriteError, missingFields: $missingFields, lockedFields: $lockedFields, trimmedFields: $trimmedFields, ocrSeeded: $ocrSeeded, ocrLowConfidenceKeys: $ocrLowConfidenceKeys, ocrNotice: $ocrNotice, watermarkText: $watermarkText, showWatermark: $showWatermark, watermarkImage: $watermarkImage, watermarkSize: $watermarkSize, watermarkOffset: $watermarkOffset, brandName: $brandName, brandHandle: $brandHandle, showBrandFooter: $showBrandFooter, kitMode: $kitMode, surfaceMode: $surfaceMode, scrimStep: $scrimStep, duotoneStrength: $duotoneStrength, bandPosition: $bandPosition, imageOpacity: $imageOpacity, backgroundBlurRadius: $backgroundBlurRadius, badgeText: $badgeText, accentColor: $accentColor, previewScale: $previewScale, backgroundType: $backgroundType, presetBackground: $presetBackground, textShadowRadius: $textShadowRadius, textShadowColor: $textShadowColor, isGlowEnabled: $isGlowEnabled, headlineOffset: $headlineOffset, subtextOffset: $subtextOffset, microStatOffset: $microStatOffset, undoStack: $undoStack, redoStack: $redoStack)';
}


}

/// @nodoc
abstract mixin class $CardGeneratorStateCopyWith<$Res>  {
  factory $CardGeneratorStateCopyWith(CardGeneratorState value, $Res Function(CardGeneratorState) _then) = _$CardGeneratorStateCopyWithImpl;
@useResult
$Res call({
 CardBrief? brief, CardData? cardData, bool isExtracting, String? extractionError, CardTemplate selectedTemplate, CardRatio selectedRatio, AppFont selectedFont, double headlineScale, ImagePosition imagePosition, PhotoFilter photoFilter, bool templateCompact, String? activePanel, String? focusedField, File? backgroundImage, double scrimOpacity, bool showSafeZone, bool useVignette, bool showGrainOverlay, bool useAutoPalette, List<Color>? extractedPalette, List<double>? cropMatrix, Offset? focalPoint, bool isPickingFocalPoint, Set<String> rewritingFields, String? rewriteError, Set<String> missingFields, Set<String> lockedFields, Set<String> trimmedFields, bool ocrSeeded, Set<String> ocrLowConfidenceKeys, String? ocrNotice, String? watermarkText, bool showWatermark, File? watermarkImage, double watermarkSize, Offset watermarkOffset, String? brandName, String? brandHandle, bool showBrandFooter, KitMode kitMode, SurfaceMode surfaceMode, ScrimStep scrimStep, DuotoneStrength duotoneStrength, BandPosition bandPosition, double imageOpacity, double backgroundBlurRadius, String? badgeText, Color? accentColor, double previewScale, BackgroundType backgroundType, PresetBackground? presetBackground, double textShadowRadius, Color? textShadowColor, bool isGlowEnabled, Offset headlineOffset, Offset subtextOffset, Offset microStatOffset, List<CardConfigSnapshot> undoStack, List<CardConfigSnapshot> redoStack
});


$CardDataCopyWith<$Res>? get cardData;

}
/// @nodoc
class _$CardGeneratorStateCopyWithImpl<$Res>
    implements $CardGeneratorStateCopyWith<$Res> {
  _$CardGeneratorStateCopyWithImpl(this._self, this._then);

  final CardGeneratorState _self;
  final $Res Function(CardGeneratorState) _then;

/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? brief = freezed,Object? cardData = freezed,Object? isExtracting = null,Object? extractionError = freezed,Object? selectedTemplate = null,Object? selectedRatio = null,Object? selectedFont = null,Object? headlineScale = null,Object? imagePosition = null,Object? photoFilter = null,Object? templateCompact = null,Object? activePanel = freezed,Object? focusedField = freezed,Object? backgroundImage = freezed,Object? scrimOpacity = null,Object? showSafeZone = null,Object? useVignette = null,Object? showGrainOverlay = null,Object? useAutoPalette = null,Object? extractedPalette = freezed,Object? cropMatrix = freezed,Object? focalPoint = freezed,Object? isPickingFocalPoint = null,Object? rewritingFields = null,Object? rewriteError = freezed,Object? missingFields = null,Object? lockedFields = null,Object? trimmedFields = null,Object? ocrSeeded = null,Object? ocrLowConfidenceKeys = null,Object? ocrNotice = freezed,Object? watermarkText = freezed,Object? showWatermark = null,Object? watermarkImage = freezed,Object? watermarkSize = null,Object? watermarkOffset = null,Object? brandName = freezed,Object? brandHandle = freezed,Object? showBrandFooter = null,Object? kitMode = null,Object? surfaceMode = null,Object? scrimStep = null,Object? duotoneStrength = null,Object? bandPosition = null,Object? imageOpacity = null,Object? backgroundBlurRadius = null,Object? badgeText = freezed,Object? accentColor = freezed,Object? previewScale = null,Object? backgroundType = null,Object? presetBackground = freezed,Object? textShadowRadius = null,Object? textShadowColor = freezed,Object? isGlowEnabled = null,Object? headlineOffset = null,Object? subtextOffset = null,Object? microStatOffset = null,Object? undoStack = null,Object? redoStack = null,}) {
  return _then(CardGeneratorState(
brief: freezed == brief ? _self.brief : brief // ignore: cast_nullable_to_non_nullable
as CardBrief?,cardData: freezed == cardData ? _self.cardData : cardData // ignore: cast_nullable_to_non_nullable
as CardData?,isExtracting: null == isExtracting ? _self.isExtracting : isExtracting // ignore: cast_nullable_to_non_nullable
as bool,extractionError: freezed == extractionError ? _self.extractionError : extractionError // ignore: cast_nullable_to_non_nullable
as String?,selectedTemplate: null == selectedTemplate ? _self.selectedTemplate : selectedTemplate // ignore: cast_nullable_to_non_nullable
as CardTemplate,selectedRatio: null == selectedRatio ? _self.selectedRatio : selectedRatio // ignore: cast_nullable_to_non_nullable
as CardRatio,selectedFont: null == selectedFont ? _self.selectedFont : selectedFont // ignore: cast_nullable_to_non_nullable
as AppFont,headlineScale: null == headlineScale ? _self.headlineScale : headlineScale // ignore: cast_nullable_to_non_nullable
as double,imagePosition: null == imagePosition ? _self.imagePosition : imagePosition // ignore: cast_nullable_to_non_nullable
as ImagePosition,photoFilter: null == photoFilter ? _self.photoFilter : photoFilter // ignore: cast_nullable_to_non_nullable
as PhotoFilter,templateCompact: null == templateCompact ? _self.templateCompact : templateCompact // ignore: cast_nullable_to_non_nullable
as bool,activePanel: freezed == activePanel ? _self.activePanel : activePanel // ignore: cast_nullable_to_non_nullable
as String?,focusedField: freezed == focusedField ? _self.focusedField : focusedField // ignore: cast_nullable_to_non_nullable
as String?,backgroundImage: freezed == backgroundImage ? _self.backgroundImage : backgroundImage // ignore: cast_nullable_to_non_nullable
as File?,scrimOpacity: null == scrimOpacity ? _self.scrimOpacity : scrimOpacity // ignore: cast_nullable_to_non_nullable
as double,showSafeZone: null == showSafeZone ? _self.showSafeZone : showSafeZone // ignore: cast_nullable_to_non_nullable
as bool,useVignette: null == useVignette ? _self.useVignette : useVignette // ignore: cast_nullable_to_non_nullable
as bool,showGrainOverlay: null == showGrainOverlay ? _self.showGrainOverlay : showGrainOverlay // ignore: cast_nullable_to_non_nullable
as bool,useAutoPalette: null == useAutoPalette ? _self.useAutoPalette : useAutoPalette // ignore: cast_nullable_to_non_nullable
as bool,extractedPalette: freezed == extractedPalette ? _self.extractedPalette : extractedPalette // ignore: cast_nullable_to_non_nullable
as List<Color>?,cropMatrix: freezed == cropMatrix ? _self.cropMatrix : cropMatrix // ignore: cast_nullable_to_non_nullable
as List<double>?,focalPoint: freezed == focalPoint ? _self.focalPoint : focalPoint // ignore: cast_nullable_to_non_nullable
as Offset?,isPickingFocalPoint: null == isPickingFocalPoint ? _self.isPickingFocalPoint : isPickingFocalPoint // ignore: cast_nullable_to_non_nullable
as bool,rewritingFields: null == rewritingFields ? _self.rewritingFields : rewritingFields // ignore: cast_nullable_to_non_nullable
as Set<String>,rewriteError: freezed == rewriteError ? _self.rewriteError : rewriteError // ignore: cast_nullable_to_non_nullable
as String?,missingFields: null == missingFields ? _self.missingFields : missingFields // ignore: cast_nullable_to_non_nullable
as Set<String>,lockedFields: null == lockedFields ? _self.lockedFields : lockedFields // ignore: cast_nullable_to_non_nullable
as Set<String>,trimmedFields: null == trimmedFields ? _self.trimmedFields : trimmedFields // ignore: cast_nullable_to_non_nullable
as Set<String>,ocrSeeded: null == ocrSeeded ? _self.ocrSeeded : ocrSeeded // ignore: cast_nullable_to_non_nullable
as bool,ocrLowConfidenceKeys: null == ocrLowConfidenceKeys ? _self.ocrLowConfidenceKeys : ocrLowConfidenceKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,ocrNotice: freezed == ocrNotice ? _self.ocrNotice : ocrNotice // ignore: cast_nullable_to_non_nullable
as String?,watermarkText: freezed == watermarkText ? _self.watermarkText : watermarkText // ignore: cast_nullable_to_non_nullable
as String?,showWatermark: null == showWatermark ? _self.showWatermark : showWatermark // ignore: cast_nullable_to_non_nullable
as bool,watermarkImage: freezed == watermarkImage ? _self.watermarkImage : watermarkImage // ignore: cast_nullable_to_non_nullable
as File?,watermarkSize: null == watermarkSize ? _self.watermarkSize : watermarkSize // ignore: cast_nullable_to_non_nullable
as double,watermarkOffset: null == watermarkOffset ? _self.watermarkOffset : watermarkOffset // ignore: cast_nullable_to_non_nullable
as Offset,brandName: freezed == brandName ? _self.brandName : brandName // ignore: cast_nullable_to_non_nullable
as String?,brandHandle: freezed == brandHandle ? _self.brandHandle : brandHandle // ignore: cast_nullable_to_non_nullable
as String?,showBrandFooter: null == showBrandFooter ? _self.showBrandFooter : showBrandFooter // ignore: cast_nullable_to_non_nullable
as bool,kitMode: null == kitMode ? _self.kitMode : kitMode // ignore: cast_nullable_to_non_nullable
as KitMode,surfaceMode: null == surfaceMode ? _self.surfaceMode : surfaceMode // ignore: cast_nullable_to_non_nullable
as SurfaceMode,scrimStep: null == scrimStep ? _self.scrimStep : scrimStep // ignore: cast_nullable_to_non_nullable
as ScrimStep,duotoneStrength: null == duotoneStrength ? _self.duotoneStrength : duotoneStrength // ignore: cast_nullable_to_non_nullable
as DuotoneStrength,bandPosition: null == bandPosition ? _self.bandPosition : bandPosition // ignore: cast_nullable_to_non_nullable
as BandPosition,imageOpacity: null == imageOpacity ? _self.imageOpacity : imageOpacity // ignore: cast_nullable_to_non_nullable
as double,backgroundBlurRadius: null == backgroundBlurRadius ? _self.backgroundBlurRadius : backgroundBlurRadius // ignore: cast_nullable_to_non_nullable
as double,badgeText: freezed == badgeText ? _self.badgeText : badgeText // ignore: cast_nullable_to_non_nullable
as String?,accentColor: freezed == accentColor ? _self.accentColor : accentColor // ignore: cast_nullable_to_non_nullable
as Color?,previewScale: null == previewScale ? _self.previewScale : previewScale // ignore: cast_nullable_to_non_nullable
as double,backgroundType: null == backgroundType ? _self.backgroundType : backgroundType // ignore: cast_nullable_to_non_nullable
as BackgroundType,presetBackground: freezed == presetBackground ? _self.presetBackground : presetBackground // ignore: cast_nullable_to_non_nullable
as PresetBackground?,textShadowRadius: null == textShadowRadius ? _self.textShadowRadius : textShadowRadius // ignore: cast_nullable_to_non_nullable
as double,textShadowColor: freezed == textShadowColor ? _self.textShadowColor : textShadowColor // ignore: cast_nullable_to_non_nullable
as Color?,isGlowEnabled: null == isGlowEnabled ? _self.isGlowEnabled : isGlowEnabled // ignore: cast_nullable_to_non_nullable
as bool,headlineOffset: null == headlineOffset ? _self.headlineOffset : headlineOffset // ignore: cast_nullable_to_non_nullable
as Offset,subtextOffset: null == subtextOffset ? _self.subtextOffset : subtextOffset // ignore: cast_nullable_to_non_nullable
as Offset,microStatOffset: null == microStatOffset ? _self.microStatOffset : microStatOffset // ignore: cast_nullable_to_non_nullable
as Offset,undoStack: null == undoStack ? _self.undoStack : undoStack // ignore: cast_nullable_to_non_nullable
as List<CardConfigSnapshot>,redoStack: null == redoStack ? _self.redoStack : redoStack // ignore: cast_nullable_to_non_nullable
as List<CardConfigSnapshot>,
  ));
}
/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CardDataCopyWith<$Res>? get cardData {
    if (_self.cardData == null) {
    return null;
  }

  return $CardDataCopyWith<$Res>(_self.cardData!, (value) {
    return _then(_self.copyWith(cardData: value));
  });
}
}


/// Adds pattern-matching-related methods to [CardGeneratorState].
extension CardGeneratorStatePatterns on CardGeneratorState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CardGeneratorState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CardGeneratorState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CardGeneratorState value)  $default,){
final _that = this;
switch (_that) {
case _CardGeneratorState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CardGeneratorState value)?  $default,){
final _that = this;
switch (_that) {
case _CardGeneratorState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( CardBrief? brief,  CardData? cardData,  bool isExtracting,  String? extractionError,  CardTemplate selectedTemplate,  CardRatio selectedRatio,  AppFont selectedFont,  double headlineScale,  ImagePosition imagePosition,  PhotoFilter photoFilter,  bool templateCompact,  String? activePanel,  String? focusedField,  File? backgroundImage,  double scrimOpacity,  bool showSafeZone,  bool useVignette,  bool showGrainOverlay,  bool useAutoPalette,  List<Color>? extractedPalette,  List<double>? cropMatrix,  Offset? focalPoint,  bool isPickingFocalPoint,  Set<String> rewritingFields,  String? rewriteError,  Set<String> missingFields,  Set<String> lockedFields,  Set<String> trimmedFields,  bool ocrSeeded,  Set<String> ocrLowConfidenceKeys,  String? ocrNotice,  String? watermarkText,  bool showWatermark,  File? watermarkImage,  double watermarkSize,  Offset watermarkOffset,  String? brandName,  String? brandHandle,  bool showBrandFooter,  KitMode kitMode,  SurfaceMode surfaceMode,  ScrimStep scrimStep,  DuotoneStrength duotoneStrength,  BandPosition bandPosition,  double imageOpacity,  double backgroundBlurRadius,  String? badgeText,  Color? accentColor,  double previewScale,  BackgroundType backgroundType,  PresetBackground? presetBackground,  double textShadowRadius,  Color? textShadowColor,  bool isGlowEnabled,  Offset headlineOffset,  Offset subtextOffset,  Offset microStatOffset,  List<CardConfigSnapshot> undoStack,  List<CardConfigSnapshot> redoStack)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CardGeneratorState() when $default != null:
return $default(_that.brief,_that.cardData,_that.isExtracting,_that.extractionError,_that.selectedTemplate,_that.selectedRatio,_that.selectedFont,_that.headlineScale,_that.imagePosition,_that.photoFilter,_that.templateCompact,_that.activePanel,_that.focusedField,_that.backgroundImage,_that.scrimOpacity,_that.showSafeZone,_that.useVignette,_that.showGrainOverlay,_that.useAutoPalette,_that.extractedPalette,_that.cropMatrix,_that.focalPoint,_that.isPickingFocalPoint,_that.rewritingFields,_that.rewriteError,_that.missingFields,_that.lockedFields,_that.trimmedFields,_that.ocrSeeded,_that.ocrLowConfidenceKeys,_that.ocrNotice,_that.watermarkText,_that.showWatermark,_that.watermarkImage,_that.watermarkSize,_that.watermarkOffset,_that.brandName,_that.brandHandle,_that.showBrandFooter,_that.kitMode,_that.surfaceMode,_that.scrimStep,_that.duotoneStrength,_that.bandPosition,_that.imageOpacity,_that.backgroundBlurRadius,_that.badgeText,_that.accentColor,_that.previewScale,_that.backgroundType,_that.presetBackground,_that.textShadowRadius,_that.textShadowColor,_that.isGlowEnabled,_that.headlineOffset,_that.subtextOffset,_that.microStatOffset,_that.undoStack,_that.redoStack);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( CardBrief? brief,  CardData? cardData,  bool isExtracting,  String? extractionError,  CardTemplate selectedTemplate,  CardRatio selectedRatio,  AppFont selectedFont,  double headlineScale,  ImagePosition imagePosition,  PhotoFilter photoFilter,  bool templateCompact,  String? activePanel,  String? focusedField,  File? backgroundImage,  double scrimOpacity,  bool showSafeZone,  bool useVignette,  bool showGrainOverlay,  bool useAutoPalette,  List<Color>? extractedPalette,  List<double>? cropMatrix,  Offset? focalPoint,  bool isPickingFocalPoint,  Set<String> rewritingFields,  String? rewriteError,  Set<String> missingFields,  Set<String> lockedFields,  Set<String> trimmedFields,  bool ocrSeeded,  Set<String> ocrLowConfidenceKeys,  String? ocrNotice,  String? watermarkText,  bool showWatermark,  File? watermarkImage,  double watermarkSize,  Offset watermarkOffset,  String? brandName,  String? brandHandle,  bool showBrandFooter,  KitMode kitMode,  SurfaceMode surfaceMode,  ScrimStep scrimStep,  DuotoneStrength duotoneStrength,  BandPosition bandPosition,  double imageOpacity,  double backgroundBlurRadius,  String? badgeText,  Color? accentColor,  double previewScale,  BackgroundType backgroundType,  PresetBackground? presetBackground,  double textShadowRadius,  Color? textShadowColor,  bool isGlowEnabled,  Offset headlineOffset,  Offset subtextOffset,  Offset microStatOffset,  List<CardConfigSnapshot> undoStack,  List<CardConfigSnapshot> redoStack)  $default,) {final _that = this;
switch (_that) {
case _CardGeneratorState():
return $default(_that.brief,_that.cardData,_that.isExtracting,_that.extractionError,_that.selectedTemplate,_that.selectedRatio,_that.selectedFont,_that.headlineScale,_that.imagePosition,_that.photoFilter,_that.templateCompact,_that.activePanel,_that.focusedField,_that.backgroundImage,_that.scrimOpacity,_that.showSafeZone,_that.useVignette,_that.showGrainOverlay,_that.useAutoPalette,_that.extractedPalette,_that.cropMatrix,_that.focalPoint,_that.isPickingFocalPoint,_that.rewritingFields,_that.rewriteError,_that.missingFields,_that.lockedFields,_that.trimmedFields,_that.ocrSeeded,_that.ocrLowConfidenceKeys,_that.ocrNotice,_that.watermarkText,_that.showWatermark,_that.watermarkImage,_that.watermarkSize,_that.watermarkOffset,_that.brandName,_that.brandHandle,_that.showBrandFooter,_that.kitMode,_that.surfaceMode,_that.scrimStep,_that.duotoneStrength,_that.bandPosition,_that.imageOpacity,_that.backgroundBlurRadius,_that.badgeText,_that.accentColor,_that.previewScale,_that.backgroundType,_that.presetBackground,_that.textShadowRadius,_that.textShadowColor,_that.isGlowEnabled,_that.headlineOffset,_that.subtextOffset,_that.microStatOffset,_that.undoStack,_that.redoStack);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( CardBrief? brief,  CardData? cardData,  bool isExtracting,  String? extractionError,  CardTemplate selectedTemplate,  CardRatio selectedRatio,  AppFont selectedFont,  double headlineScale,  ImagePosition imagePosition,  PhotoFilter photoFilter,  bool templateCompact,  String? activePanel,  String? focusedField,  File? backgroundImage,  double scrimOpacity,  bool showSafeZone,  bool useVignette,  bool showGrainOverlay,  bool useAutoPalette,  List<Color>? extractedPalette,  List<double>? cropMatrix,  Offset? focalPoint,  bool isPickingFocalPoint,  Set<String> rewritingFields,  String? rewriteError,  Set<String> missingFields,  Set<String> lockedFields,  Set<String> trimmedFields,  bool ocrSeeded,  Set<String> ocrLowConfidenceKeys,  String? ocrNotice,  String? watermarkText,  bool showWatermark,  File? watermarkImage,  double watermarkSize,  Offset watermarkOffset,  String? brandName,  String? brandHandle,  bool showBrandFooter,  KitMode kitMode,  SurfaceMode surfaceMode,  ScrimStep scrimStep,  DuotoneStrength duotoneStrength,  BandPosition bandPosition,  double imageOpacity,  double backgroundBlurRadius,  String? badgeText,  Color? accentColor,  double previewScale,  BackgroundType backgroundType,  PresetBackground? presetBackground,  double textShadowRadius,  Color? textShadowColor,  bool isGlowEnabled,  Offset headlineOffset,  Offset subtextOffset,  Offset microStatOffset,  List<CardConfigSnapshot> undoStack,  List<CardConfigSnapshot> redoStack)?  $default,) {final _that = this;
switch (_that) {
case _CardGeneratorState() when $default != null:
return $default(_that.brief,_that.cardData,_that.isExtracting,_that.extractionError,_that.selectedTemplate,_that.selectedRatio,_that.selectedFont,_that.headlineScale,_that.imagePosition,_that.photoFilter,_that.templateCompact,_that.activePanel,_that.focusedField,_that.backgroundImage,_that.scrimOpacity,_that.showSafeZone,_that.useVignette,_that.showGrainOverlay,_that.useAutoPalette,_that.extractedPalette,_that.cropMatrix,_that.focalPoint,_that.isPickingFocalPoint,_that.rewritingFields,_that.rewriteError,_that.missingFields,_that.lockedFields,_that.trimmedFields,_that.ocrSeeded,_that.ocrLowConfidenceKeys,_that.ocrNotice,_that.watermarkText,_that.showWatermark,_that.watermarkImage,_that.watermarkSize,_that.watermarkOffset,_that.brandName,_that.brandHandle,_that.showBrandFooter,_that.kitMode,_that.surfaceMode,_that.scrimStep,_that.duotoneStrength,_that.bandPosition,_that.imageOpacity,_that.backgroundBlurRadius,_that.badgeText,_that.accentColor,_that.previewScale,_that.backgroundType,_that.presetBackground,_that.textShadowRadius,_that.textShadowColor,_that.isGlowEnabled,_that.headlineOffset,_that.subtextOffset,_that.microStatOffset,_that.undoStack,_that.redoStack);case _:
  return null;

}
}

}

/// @nodoc


class _CardGeneratorState extends CardGeneratorState {
  const _CardGeneratorState({this.brief, this.cardData, this.isExtracting = false, this.extractionError, this.selectedTemplate = CardTemplate.breakingNews, this.selectedRatio = CardRatio.portrait45, this.selectedFont = AppFont.defaultFont, this.headlineScale = 1.0, this.imagePosition = ImagePosition.background, this.photoFilter = PhotoFilter.none, this.templateCompact = true, this.activePanel, this.focusedField, this.backgroundImage, this.scrimOpacity = 0.55, this.showSafeZone = false, this.useVignette = false, this.showGrainOverlay = false, this.useAutoPalette = false,  List<Color>? extractedPalette,  List<double>? cropMatrix, this.focalPoint, this.isPickingFocalPoint = false,  Set<String> rewritingFields = const {}, this.rewriteError,  Set<String> missingFields = const {},  Set<String> lockedFields = const {},  Set<String> trimmedFields = const {}, this.ocrSeeded = false,  Set<String> ocrLowConfidenceKeys = const {}, this.ocrNotice, this.watermarkText, this.showWatermark = false, this.watermarkImage, this.watermarkSize = 60.0, this.watermarkOffset = const Offset(0.85, 0.9), this.brandName, this.brandHandle, this.showBrandFooter = true, this.kitMode = KitMode.home, this.surfaceMode = SurfaceMode.solid, this.scrimStep = ScrimStep.medium, this.duotoneStrength = DuotoneStrength.medium, this.bandPosition = BandPosition.topBand, this.imageOpacity = 1.0, this.backgroundBlurRadius = 0.0, this.badgeText, this.accentColor, this.previewScale = 1.0, this.backgroundType = BackgroundType.gradient, this.presetBackground, this.textShadowRadius = 0.0, this.textShadowColor, this.isGlowEnabled = false, this.headlineOffset = const Offset(0.5, 0.2), this.subtextOffset = const Offset(0.5, 0.5), this.microStatOffset = const Offset(0.5, 0.8),  List<CardConfigSnapshot> undoStack = const [],  List<CardConfigSnapshot> redoStack = const []}): _extractedPalette = extractedPalette,_cropMatrix = cropMatrix,_rewritingFields = rewritingFields,_missingFields = missingFields,_lockedFields = lockedFields,_trimmedFields = trimmedFields,_ocrLowConfidenceKeys = ocrLowConfidenceKeys,_undoStack = undoStack,_redoStack = redoStack,super._();
  

@override final  CardBrief? brief;
@override final  CardData? cardData;
@override@JsonKey() final  bool isExtracting;
@override final  String? extractionError;
@override@JsonKey() final  CardTemplate selectedTemplate;
@override@JsonKey() final  CardRatio selectedRatio;
@override@JsonKey() final  AppFont selectedFont;
@override@JsonKey() final  double headlineScale;
@override@JsonKey() final  ImagePosition imagePosition;
@override@JsonKey() final  PhotoFilter photoFilter;
@override@JsonKey() final  bool templateCompact;
@override final  String? activePanel;
@override final  String? focusedField;
@override final  File? backgroundImage;
@override@JsonKey() final  double scrimOpacity;
@override@JsonKey() final  bool showSafeZone;
@override@JsonKey() final  bool useVignette;
@override@JsonKey() final  bool showGrainOverlay;
@override@JsonKey() final  bool useAutoPalette;
 final  List<Color>? _extractedPalette;
@override List<Color>? get extractedPalette {
  final value = _extractedPalette;
  if (value == null) return null;
  if (_extractedPalette is EqualUnmodifiableListView) return _extractedPalette;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

 final  List<double>? _cropMatrix;
@override List<double>? get cropMatrix {
  final value = _cropMatrix;
  if (value == null) return null;
  if (_cropMatrix is EqualUnmodifiableListView) return _cropMatrix;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

/// Normalized (0..1, 0..1) photo focal point the background composition
/// anchors on. Null = centre. Snapshotted with the crop so undo
/// restores framing exactly.
@override final  Offset? focalPoint;
/// Ephemeral: the user tapped "Set focal point" and the next photo tap
/// on the canvas sets [focalPoint]. Never snapshotted.
@override@JsonKey() final  bool isPickingFocalPoint;
 final  Set<String> _rewritingFields;
@override@JsonKey() Set<String> get rewritingFields {
  if (_rewritingFields is EqualUnmodifiableSetView) return _rewritingFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_rewritingFields);
}

@override final  String? rewriteError;
 final  Set<String> _missingFields;
@override@JsonKey() Set<String> get missingFields {
  if (_missingFields is EqualUnmodifiableSetView) return _missingFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_missingFields);
}

/// Field keys the user locked in Studio Deck. Locked fields are
/// preserved by AI Rewrite All and skipped by gap-fill. Session-only.
 final  Set<String> _lockedFields;
/// Field keys the user locked in Studio Deck. Locked fields are
/// preserved by AI Rewrite All and skipped by gap-fill. Session-only.
@override@JsonKey() Set<String> get lockedFields {
  if (_lockedFields is EqualUnmodifiableSetView) return _lockedFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_lockedFields);
}

/// Field keys whose canvas text is currently trimmed (does not fit even
/// at the minimum font size). Ephemeral feedback recomputed on render —
/// deliberately NOT snapshotted (like lockedFields).
 final  Set<String> _trimmedFields;
/// Field keys whose canvas text is currently trimmed (does not fit even
/// at the minimum font size). Ephemeral feedback recomputed on render —
/// deliberately NOT snapshotted (like lockedFields).
@override@JsonKey() Set<String> get trimmedFields {
  if (_trimmedFields is EqualUnmodifiableSetView) return _trimmedFields;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_trimmedFields);
}

/// True when the current card came from a local OCR handoff. The screen
/// skips its normal AI auto-initialize once so the draft survives route
/// entry.
@override@JsonKey() final  bool ocrSeeded;
 final  Set<String> _ocrLowConfidenceKeys;
@override@JsonKey() Set<String> get ocrLowConfidenceKeys {
  if (_ocrLowConfidenceKeys is EqualUnmodifiableSetView) return _ocrLowConfidenceKeys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_ocrLowConfidenceKeys);
}

@override final  String? ocrNotice;
@override final  String? watermarkText;
@override@JsonKey() final  bool showWatermark;
@override final  File? watermarkImage;
@override@JsonKey() final  double watermarkSize;
@override@JsonKey() final  Offset watermarkOffset;
@override final  String? brandName;
@override final  String? brandHandle;
@override@JsonKey() final  bool showBrandFooter;
@override@JsonKey() final  KitMode kitMode;
@override@JsonKey() final  SurfaceMode surfaceMode;
@override@JsonKey() final  ScrimStep scrimStep;
@override@JsonKey() final  DuotoneStrength duotoneStrength;
@override@JsonKey() final  BandPosition bandPosition;
@override@JsonKey() final  double imageOpacity;
@override@JsonKey() final  double backgroundBlurRadius;
@override final  String? badgeText;
@override final  Color? accentColor;
@override@JsonKey() final  double previewScale;
@override@JsonKey() final  BackgroundType backgroundType;
@override final  PresetBackground? presetBackground;
@override@JsonKey() final  double textShadowRadius;
@override final  Color? textShadowColor;
@override@JsonKey() final  bool isGlowEnabled;
@override@JsonKey() final  Offset headlineOffset;
@override@JsonKey() final  Offset subtextOffset;
@override@JsonKey() final  Offset microStatOffset;
 final  List<CardConfigSnapshot> _undoStack;
@override@JsonKey() List<CardConfigSnapshot> get undoStack {
  if (_undoStack is EqualUnmodifiableListView) return _undoStack;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_undoStack);
}

 final  List<CardConfigSnapshot> _redoStack;
@override@JsonKey() List<CardConfigSnapshot> get redoStack {
  if (_redoStack is EqualUnmodifiableListView) return _redoStack;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_redoStack);
}


/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CardGeneratorStateCopyWith<_CardGeneratorState> get copyWith => __$CardGeneratorStateCopyWithImpl<_CardGeneratorState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CardGeneratorState&&(identical(other.brief, brief) || other.brief == brief)&&(identical(other.cardData, cardData) || other.cardData == cardData)&&(identical(other.isExtracting, isExtracting) || other.isExtracting == isExtracting)&&(identical(other.extractionError, extractionError) || other.extractionError == extractionError)&&(identical(other.selectedTemplate, selectedTemplate) || other.selectedTemplate == selectedTemplate)&&(identical(other.selectedRatio, selectedRatio) || other.selectedRatio == selectedRatio)&&(identical(other.selectedFont, selectedFont) || other.selectedFont == selectedFont)&&(identical(other.headlineScale, headlineScale) || other.headlineScale == headlineScale)&&(identical(other.imagePosition, imagePosition) || other.imagePosition == imagePosition)&&(identical(other.photoFilter, photoFilter) || other.photoFilter == photoFilter)&&(identical(other.templateCompact, templateCompact) || other.templateCompact == templateCompact)&&(identical(other.activePanel, activePanel) || other.activePanel == activePanel)&&(identical(other.focusedField, focusedField) || other.focusedField == focusedField)&&(identical(other.backgroundImage, backgroundImage) || other.backgroundImage == backgroundImage)&&(identical(other.scrimOpacity, scrimOpacity) || other.scrimOpacity == scrimOpacity)&&(identical(other.showSafeZone, showSafeZone) || other.showSafeZone == showSafeZone)&&(identical(other.useVignette, useVignette) || other.useVignette == useVignette)&&(identical(other.showGrainOverlay, showGrainOverlay) || other.showGrainOverlay == showGrainOverlay)&&(identical(other.useAutoPalette, useAutoPalette) || other.useAutoPalette == useAutoPalette)&&const DeepCollectionEquality().equals(other._extractedPalette, _extractedPalette)&&const DeepCollectionEquality().equals(other._cropMatrix, _cropMatrix)&&(identical(other.focalPoint, focalPoint) || other.focalPoint == focalPoint)&&(identical(other.isPickingFocalPoint, isPickingFocalPoint) || other.isPickingFocalPoint == isPickingFocalPoint)&&const DeepCollectionEquality().equals(other._rewritingFields, _rewritingFields)&&(identical(other.rewriteError, rewriteError) || other.rewriteError == rewriteError)&&const DeepCollectionEquality().equals(other._missingFields, _missingFields)&&const DeepCollectionEquality().equals(other._lockedFields, _lockedFields)&&const DeepCollectionEquality().equals(other._trimmedFields, _trimmedFields)&&(identical(other.ocrSeeded, ocrSeeded) || other.ocrSeeded == ocrSeeded)&&const DeepCollectionEquality().equals(other._ocrLowConfidenceKeys, _ocrLowConfidenceKeys)&&(identical(other.ocrNotice, ocrNotice) || other.ocrNotice == ocrNotice)&&(identical(other.watermarkText, watermarkText) || other.watermarkText == watermarkText)&&(identical(other.showWatermark, showWatermark) || other.showWatermark == showWatermark)&&(identical(other.watermarkImage, watermarkImage) || other.watermarkImage == watermarkImage)&&(identical(other.watermarkSize, watermarkSize) || other.watermarkSize == watermarkSize)&&(identical(other.watermarkOffset, watermarkOffset) || other.watermarkOffset == watermarkOffset)&&(identical(other.brandName, brandName) || other.brandName == brandName)&&(identical(other.brandHandle, brandHandle) || other.brandHandle == brandHandle)&&(identical(other.showBrandFooter, showBrandFooter) || other.showBrandFooter == showBrandFooter)&&(identical(other.kitMode, kitMode) || other.kitMode == kitMode)&&(identical(other.surfaceMode, surfaceMode) || other.surfaceMode == surfaceMode)&&(identical(other.scrimStep, scrimStep) || other.scrimStep == scrimStep)&&(identical(other.duotoneStrength, duotoneStrength) || other.duotoneStrength == duotoneStrength)&&(identical(other.bandPosition, bandPosition) || other.bandPosition == bandPosition)&&(identical(other.imageOpacity, imageOpacity) || other.imageOpacity == imageOpacity)&&(identical(other.backgroundBlurRadius, backgroundBlurRadius) || other.backgroundBlurRadius == backgroundBlurRadius)&&(identical(other.badgeText, badgeText) || other.badgeText == badgeText)&&(identical(other.accentColor, accentColor) || other.accentColor == accentColor)&&(identical(other.previewScale, previewScale) || other.previewScale == previewScale)&&(identical(other.backgroundType, backgroundType) || other.backgroundType == backgroundType)&&(identical(other.presetBackground, presetBackground) || other.presetBackground == presetBackground)&&(identical(other.textShadowRadius, textShadowRadius) || other.textShadowRadius == textShadowRadius)&&(identical(other.textShadowColor, textShadowColor) || other.textShadowColor == textShadowColor)&&(identical(other.isGlowEnabled, isGlowEnabled) || other.isGlowEnabled == isGlowEnabled)&&(identical(other.headlineOffset, headlineOffset) || other.headlineOffset == headlineOffset)&&(identical(other.subtextOffset, subtextOffset) || other.subtextOffset == subtextOffset)&&(identical(other.microStatOffset, microStatOffset) || other.microStatOffset == microStatOffset)&&const DeepCollectionEquality().equals(other._undoStack, _undoStack)&&const DeepCollectionEquality().equals(other._redoStack, _redoStack));
}


@override
int get hashCode => Object.hashAll([runtimeType,brief,cardData,isExtracting,extractionError,selectedTemplate,selectedRatio,selectedFont,headlineScale,imagePosition,photoFilter,templateCompact,activePanel,focusedField,backgroundImage,scrimOpacity,showSafeZone,useVignette,showGrainOverlay,useAutoPalette,const DeepCollectionEquality().hash(_extractedPalette),const DeepCollectionEquality().hash(_cropMatrix),focalPoint,isPickingFocalPoint,const DeepCollectionEquality().hash(_rewritingFields),rewriteError,const DeepCollectionEquality().hash(_missingFields),const DeepCollectionEquality().hash(_lockedFields),const DeepCollectionEquality().hash(_trimmedFields),ocrSeeded,const DeepCollectionEquality().hash(_ocrLowConfidenceKeys),ocrNotice,watermarkText,showWatermark,watermarkImage,watermarkSize,watermarkOffset,brandName,brandHandle,showBrandFooter,kitMode,surfaceMode,scrimStep,duotoneStrength,bandPosition,imageOpacity,backgroundBlurRadius,badgeText,accentColor,previewScale,backgroundType,presetBackground,textShadowRadius,textShadowColor,isGlowEnabled,headlineOffset,subtextOffset,microStatOffset,const DeepCollectionEquality().hash(_undoStack),const DeepCollectionEquality().hash(_redoStack)]);

@override
String toString() {
  return 'CardGeneratorState(brief: $brief, cardData: $cardData, isExtracting: $isExtracting, extractionError: $extractionError, selectedTemplate: $selectedTemplate, selectedRatio: $selectedRatio, selectedFont: $selectedFont, headlineScale: $headlineScale, imagePosition: $imagePosition, photoFilter: $photoFilter, templateCompact: $templateCompact, activePanel: $activePanel, focusedField: $focusedField, backgroundImage: $backgroundImage, scrimOpacity: $scrimOpacity, showSafeZone: $showSafeZone, useVignette: $useVignette, showGrainOverlay: $showGrainOverlay, useAutoPalette: $useAutoPalette, extractedPalette: $extractedPalette, cropMatrix: $cropMatrix, focalPoint: $focalPoint, isPickingFocalPoint: $isPickingFocalPoint, rewritingFields: $rewritingFields, rewriteError: $rewriteError, missingFields: $missingFields, lockedFields: $lockedFields, trimmedFields: $trimmedFields, ocrSeeded: $ocrSeeded, ocrLowConfidenceKeys: $ocrLowConfidenceKeys, ocrNotice: $ocrNotice, watermarkText: $watermarkText, showWatermark: $showWatermark, watermarkImage: $watermarkImage, watermarkSize: $watermarkSize, watermarkOffset: $watermarkOffset, brandName: $brandName, brandHandle: $brandHandle, showBrandFooter: $showBrandFooter, kitMode: $kitMode, surfaceMode: $surfaceMode, scrimStep: $scrimStep, duotoneStrength: $duotoneStrength, bandPosition: $bandPosition, imageOpacity: $imageOpacity, backgroundBlurRadius: $backgroundBlurRadius, badgeText: $badgeText, accentColor: $accentColor, previewScale: $previewScale, backgroundType: $backgroundType, presetBackground: $presetBackground, textShadowRadius: $textShadowRadius, textShadowColor: $textShadowColor, isGlowEnabled: $isGlowEnabled, headlineOffset: $headlineOffset, subtextOffset: $subtextOffset, microStatOffset: $microStatOffset, undoStack: $undoStack, redoStack: $redoStack)';
}


}

/// @nodoc
abstract mixin class _$CardGeneratorStateCopyWith<$Res> implements $CardGeneratorStateCopyWith<$Res> {
  factory _$CardGeneratorStateCopyWith(_CardGeneratorState value, $Res Function(_CardGeneratorState) _then) = __$CardGeneratorStateCopyWithImpl;
@override @useResult
$Res call({
 CardBrief? brief, CardData? cardData, bool isExtracting, String? extractionError, CardTemplate selectedTemplate, CardRatio selectedRatio, AppFont selectedFont, double headlineScale, ImagePosition imagePosition, PhotoFilter photoFilter, bool templateCompact, String? activePanel, String? focusedField, File? backgroundImage, double scrimOpacity, bool showSafeZone, bool useVignette, bool showGrainOverlay, bool useAutoPalette, List<Color>? extractedPalette, List<double>? cropMatrix, Offset? focalPoint, bool isPickingFocalPoint, Set<String> rewritingFields, String? rewriteError, Set<String> missingFields, Set<String> lockedFields, Set<String> trimmedFields, bool ocrSeeded, Set<String> ocrLowConfidenceKeys, String? ocrNotice, String? watermarkText, bool showWatermark, File? watermarkImage, double watermarkSize, Offset watermarkOffset, String? brandName, String? brandHandle, bool showBrandFooter, KitMode kitMode, SurfaceMode surfaceMode, ScrimStep scrimStep, DuotoneStrength duotoneStrength, BandPosition bandPosition, double imageOpacity, double backgroundBlurRadius, String? badgeText, Color? accentColor, double previewScale, BackgroundType backgroundType, PresetBackground? presetBackground, double textShadowRadius, Color? textShadowColor, bool isGlowEnabled, Offset headlineOffset, Offset subtextOffset, Offset microStatOffset, List<CardConfigSnapshot> undoStack, List<CardConfigSnapshot> redoStack
});


@override $CardDataCopyWith<$Res>? get cardData;

}
/// @nodoc
class __$CardGeneratorStateCopyWithImpl<$Res>
    implements _$CardGeneratorStateCopyWith<$Res> {
  __$CardGeneratorStateCopyWithImpl(this._self, this._then);

  final _CardGeneratorState _self;
  final $Res Function(_CardGeneratorState) _then;

/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? brief = freezed,Object? cardData = freezed,Object? isExtracting = null,Object? extractionError = freezed,Object? selectedTemplate = null,Object? selectedRatio = null,Object? selectedFont = null,Object? headlineScale = null,Object? imagePosition = null,Object? photoFilter = null,Object? templateCompact = null,Object? activePanel = freezed,Object? focusedField = freezed,Object? backgroundImage = freezed,Object? scrimOpacity = null,Object? showSafeZone = null,Object? useVignette = null,Object? showGrainOverlay = null,Object? useAutoPalette = null,Object? extractedPalette = freezed,Object? cropMatrix = freezed,Object? focalPoint = freezed,Object? isPickingFocalPoint = null,Object? rewritingFields = null,Object? rewriteError = freezed,Object? missingFields = null,Object? lockedFields = null,Object? trimmedFields = null,Object? ocrSeeded = null,Object? ocrLowConfidenceKeys = null,Object? ocrNotice = freezed,Object? watermarkText = freezed,Object? showWatermark = null,Object? watermarkImage = freezed,Object? watermarkSize = null,Object? watermarkOffset = null,Object? brandName = freezed,Object? brandHandle = freezed,Object? showBrandFooter = null,Object? kitMode = null,Object? surfaceMode = null,Object? scrimStep = null,Object? duotoneStrength = null,Object? bandPosition = null,Object? imageOpacity = null,Object? backgroundBlurRadius = null,Object? badgeText = freezed,Object? accentColor = freezed,Object? previewScale = null,Object? backgroundType = null,Object? presetBackground = freezed,Object? textShadowRadius = null,Object? textShadowColor = freezed,Object? isGlowEnabled = null,Object? headlineOffset = null,Object? subtextOffset = null,Object? microStatOffset = null,Object? undoStack = null,Object? redoStack = null,}) {
  return _then(_CardGeneratorState(
brief: freezed == brief ? _self.brief : brief // ignore: cast_nullable_to_non_nullable
as CardBrief?,cardData: freezed == cardData ? _self.cardData : cardData // ignore: cast_nullable_to_non_nullable
as CardData?,isExtracting: null == isExtracting ? _self.isExtracting : isExtracting // ignore: cast_nullable_to_non_nullable
as bool,extractionError: freezed == extractionError ? _self.extractionError : extractionError // ignore: cast_nullable_to_non_nullable
as String?,selectedTemplate: null == selectedTemplate ? _self.selectedTemplate : selectedTemplate // ignore: cast_nullable_to_non_nullable
as CardTemplate,selectedRatio: null == selectedRatio ? _self.selectedRatio : selectedRatio // ignore: cast_nullable_to_non_nullable
as CardRatio,selectedFont: null == selectedFont ? _self.selectedFont : selectedFont // ignore: cast_nullable_to_non_nullable
as AppFont,headlineScale: null == headlineScale ? _self.headlineScale : headlineScale // ignore: cast_nullable_to_non_nullable
as double,imagePosition: null == imagePosition ? _self.imagePosition : imagePosition // ignore: cast_nullable_to_non_nullable
as ImagePosition,photoFilter: null == photoFilter ? _self.photoFilter : photoFilter // ignore: cast_nullable_to_non_nullable
as PhotoFilter,templateCompact: null == templateCompact ? _self.templateCompact : templateCompact // ignore: cast_nullable_to_non_nullable
as bool,activePanel: freezed == activePanel ? _self.activePanel : activePanel // ignore: cast_nullable_to_non_nullable
as String?,focusedField: freezed == focusedField ? _self.focusedField : focusedField // ignore: cast_nullable_to_non_nullable
as String?,backgroundImage: freezed == backgroundImage ? _self.backgroundImage : backgroundImage // ignore: cast_nullable_to_non_nullable
as File?,scrimOpacity: null == scrimOpacity ? _self.scrimOpacity : scrimOpacity // ignore: cast_nullable_to_non_nullable
as double,showSafeZone: null == showSafeZone ? _self.showSafeZone : showSafeZone // ignore: cast_nullable_to_non_nullable
as bool,useVignette: null == useVignette ? _self.useVignette : useVignette // ignore: cast_nullable_to_non_nullable
as bool,showGrainOverlay: null == showGrainOverlay ? _self.showGrainOverlay : showGrainOverlay // ignore: cast_nullable_to_non_nullable
as bool,useAutoPalette: null == useAutoPalette ? _self.useAutoPalette : useAutoPalette // ignore: cast_nullable_to_non_nullable
as bool,extractedPalette: freezed == extractedPalette ? _self._extractedPalette : extractedPalette // ignore: cast_nullable_to_non_nullable
as List<Color>?,cropMatrix: freezed == cropMatrix ? _self._cropMatrix : cropMatrix // ignore: cast_nullable_to_non_nullable
as List<double>?,focalPoint: freezed == focalPoint ? _self.focalPoint : focalPoint // ignore: cast_nullable_to_non_nullable
as Offset?,isPickingFocalPoint: null == isPickingFocalPoint ? _self.isPickingFocalPoint : isPickingFocalPoint // ignore: cast_nullable_to_non_nullable
as bool,rewritingFields: null == rewritingFields ? _self._rewritingFields : rewritingFields // ignore: cast_nullable_to_non_nullable
as Set<String>,rewriteError: freezed == rewriteError ? _self.rewriteError : rewriteError // ignore: cast_nullable_to_non_nullable
as String?,missingFields: null == missingFields ? _self._missingFields : missingFields // ignore: cast_nullable_to_non_nullable
as Set<String>,lockedFields: null == lockedFields ? _self._lockedFields : lockedFields // ignore: cast_nullable_to_non_nullable
as Set<String>,trimmedFields: null == trimmedFields ? _self._trimmedFields : trimmedFields // ignore: cast_nullable_to_non_nullable
as Set<String>,ocrSeeded: null == ocrSeeded ? _self.ocrSeeded : ocrSeeded // ignore: cast_nullable_to_non_nullable
as bool,ocrLowConfidenceKeys: null == ocrLowConfidenceKeys ? _self._ocrLowConfidenceKeys : ocrLowConfidenceKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,ocrNotice: freezed == ocrNotice ? _self.ocrNotice : ocrNotice // ignore: cast_nullable_to_non_nullable
as String?,watermarkText: freezed == watermarkText ? _self.watermarkText : watermarkText // ignore: cast_nullable_to_non_nullable
as String?,showWatermark: null == showWatermark ? _self.showWatermark : showWatermark // ignore: cast_nullable_to_non_nullable
as bool,watermarkImage: freezed == watermarkImage ? _self.watermarkImage : watermarkImage // ignore: cast_nullable_to_non_nullable
as File?,watermarkSize: null == watermarkSize ? _self.watermarkSize : watermarkSize // ignore: cast_nullable_to_non_nullable
as double,watermarkOffset: null == watermarkOffset ? _self.watermarkOffset : watermarkOffset // ignore: cast_nullable_to_non_nullable
as Offset,brandName: freezed == brandName ? _self.brandName : brandName // ignore: cast_nullable_to_non_nullable
as String?,brandHandle: freezed == brandHandle ? _self.brandHandle : brandHandle // ignore: cast_nullable_to_non_nullable
as String?,showBrandFooter: null == showBrandFooter ? _self.showBrandFooter : showBrandFooter // ignore: cast_nullable_to_non_nullable
as bool,kitMode: null == kitMode ? _self.kitMode : kitMode // ignore: cast_nullable_to_non_nullable
as KitMode,surfaceMode: null == surfaceMode ? _self.surfaceMode : surfaceMode // ignore: cast_nullable_to_non_nullable
as SurfaceMode,scrimStep: null == scrimStep ? _self.scrimStep : scrimStep // ignore: cast_nullable_to_non_nullable
as ScrimStep,duotoneStrength: null == duotoneStrength ? _self.duotoneStrength : duotoneStrength // ignore: cast_nullable_to_non_nullable
as DuotoneStrength,bandPosition: null == bandPosition ? _self.bandPosition : bandPosition // ignore: cast_nullable_to_non_nullable
as BandPosition,imageOpacity: null == imageOpacity ? _self.imageOpacity : imageOpacity // ignore: cast_nullable_to_non_nullable
as double,backgroundBlurRadius: null == backgroundBlurRadius ? _self.backgroundBlurRadius : backgroundBlurRadius // ignore: cast_nullable_to_non_nullable
as double,badgeText: freezed == badgeText ? _self.badgeText : badgeText // ignore: cast_nullable_to_non_nullable
as String?,accentColor: freezed == accentColor ? _self.accentColor : accentColor // ignore: cast_nullable_to_non_nullable
as Color?,previewScale: null == previewScale ? _self.previewScale : previewScale // ignore: cast_nullable_to_non_nullable
as double,backgroundType: null == backgroundType ? _self.backgroundType : backgroundType // ignore: cast_nullable_to_non_nullable
as BackgroundType,presetBackground: freezed == presetBackground ? _self.presetBackground : presetBackground // ignore: cast_nullable_to_non_nullable
as PresetBackground?,textShadowRadius: null == textShadowRadius ? _self.textShadowRadius : textShadowRadius // ignore: cast_nullable_to_non_nullable
as double,textShadowColor: freezed == textShadowColor ? _self.textShadowColor : textShadowColor // ignore: cast_nullable_to_non_nullable
as Color?,isGlowEnabled: null == isGlowEnabled ? _self.isGlowEnabled : isGlowEnabled // ignore: cast_nullable_to_non_nullable
as bool,headlineOffset: null == headlineOffset ? _self.headlineOffset : headlineOffset // ignore: cast_nullable_to_non_nullable
as Offset,subtextOffset: null == subtextOffset ? _self.subtextOffset : subtextOffset // ignore: cast_nullable_to_non_nullable
as Offset,microStatOffset: null == microStatOffset ? _self.microStatOffset : microStatOffset // ignore: cast_nullable_to_non_nullable
as Offset,undoStack: null == undoStack ? _self._undoStack : undoStack // ignore: cast_nullable_to_non_nullable
as List<CardConfigSnapshot>,redoStack: null == redoStack ? _self._redoStack : redoStack // ignore: cast_nullable_to_non_nullable
as List<CardConfigSnapshot>,
  ));
}

/// Create a copy of CardGeneratorState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CardDataCopyWith<$Res>? get cardData {
    if (_self.cardData == null) {
    return null;
  }

  return $CardDataCopyWith<$Res>(_self.cardData!, (value) {
    return _then(_self.copyWith(cardData: value));
  });
}
}

// dart format on
