// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'generate_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$GenerateUiState {

 PromptLength get promptLength; GenerateState get status; GeneratingStep get generatingStep; CuratedPost? get curatedPost; List<String> get historyStack; List<String> get recentInputs; String? get errorMessage; AiProvider? get suggestedFallbackProvider; String? get rateLimitWaitMessage; String? get validationMessage; String? get pendingInput; bool get isResearchModeEnabled; List<String> get searchSources; ResearchStatus get researchStatus; String? get researchMessage; String? get researchQuery; List<ResearchSource> get researchSources; int get researchCredits; String? get researchDigest; bool get showTitle; bool get uppercaseTitle; bool get showHashtags; bool get showSource; String? get twitterExtractionUrl; bool get isExtractingImage; bool get keepStructure; bool get convertUkTimes; bool get isEditMode; Set<String> get selectedPillIds; bool get isFromShare; String? get fallbackNotice;/// Explains why a title style could not be applied naturally/truthfully
/// and a grounded fallback title was used instead. Cleared on the next
/// rewrite, manual title edit, undo, reset or error.
 String? get titleRewriteNotice;/// Local-OCR handoff to Card Studio. Set only when the user explicitly
/// chose a local OCR engine; never produced by the cloud chain.
 CardData? get pendingCardData; CardTemplate? get pendingTemplate; Set<String> get pendingOcrLowConfidenceKeys; String? get pendingOcrNotice;/// Outcome of fetching content linked inside the pasted text
/// (`LINKED CONTENT` appended blocks): the final resolved URL of the
/// first appended block, and whether anything was appended, the fetch
/// failed (text-only generation), or no link was involved.
 String get linkedUrl; LinkedContentStatus get linkedContentStatus;
/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$GenerateUiStateCopyWith<GenerateUiState> get copyWith => _$GenerateUiStateCopyWithImpl<GenerateUiState>(this as GenerateUiState, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is GenerateUiState&&(identical(other.promptLength, promptLength) || other.promptLength == promptLength)&&(identical(other.status, status) || other.status == status)&&(identical(other.generatingStep, generatingStep) || other.generatingStep == generatingStep)&&(identical(other.curatedPost, curatedPost) || other.curatedPost == curatedPost)&&const DeepCollectionEquality().equals(other.historyStack, historyStack)&&const DeepCollectionEquality().equals(other.recentInputs, recentInputs)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.suggestedFallbackProvider, suggestedFallbackProvider) || other.suggestedFallbackProvider == suggestedFallbackProvider)&&(identical(other.rateLimitWaitMessage, rateLimitWaitMessage) || other.rateLimitWaitMessage == rateLimitWaitMessage)&&(identical(other.validationMessage, validationMessage) || other.validationMessage == validationMessage)&&(identical(other.pendingInput, pendingInput) || other.pendingInput == pendingInput)&&(identical(other.isResearchModeEnabled, isResearchModeEnabled) || other.isResearchModeEnabled == isResearchModeEnabled)&&const DeepCollectionEquality().equals(other.searchSources, searchSources)&&(identical(other.researchStatus, researchStatus) || other.researchStatus == researchStatus)&&(identical(other.researchMessage, researchMessage) || other.researchMessage == researchMessage)&&(identical(other.researchQuery, researchQuery) || other.researchQuery == researchQuery)&&const DeepCollectionEquality().equals(other.researchSources, researchSources)&&(identical(other.researchCredits, researchCredits) || other.researchCredits == researchCredits)&&(identical(other.researchDigest, researchDigest) || other.researchDigest == researchDigest)&&(identical(other.showTitle, showTitle) || other.showTitle == showTitle)&&(identical(other.uppercaseTitle, uppercaseTitle) || other.uppercaseTitle == uppercaseTitle)&&(identical(other.showHashtags, showHashtags) || other.showHashtags == showHashtags)&&(identical(other.showSource, showSource) || other.showSource == showSource)&&(identical(other.twitterExtractionUrl, twitterExtractionUrl) || other.twitterExtractionUrl == twitterExtractionUrl)&&(identical(other.isExtractingImage, isExtractingImage) || other.isExtractingImage == isExtractingImage)&&(identical(other.keepStructure, keepStructure) || other.keepStructure == keepStructure)&&(identical(other.convertUkTimes, convertUkTimes) || other.convertUkTimes == convertUkTimes)&&(identical(other.isEditMode, isEditMode) || other.isEditMode == isEditMode)&&const DeepCollectionEquality().equals(other.selectedPillIds, selectedPillIds)&&(identical(other.isFromShare, isFromShare) || other.isFromShare == isFromShare)&&(identical(other.fallbackNotice, fallbackNotice) || other.fallbackNotice == fallbackNotice)&&(identical(other.titleRewriteNotice, titleRewriteNotice) || other.titleRewriteNotice == titleRewriteNotice)&&(identical(other.pendingCardData, pendingCardData) || other.pendingCardData == pendingCardData)&&(identical(other.pendingTemplate, pendingTemplate) || other.pendingTemplate == pendingTemplate)&&const DeepCollectionEquality().equals(other.pendingOcrLowConfidenceKeys, pendingOcrLowConfidenceKeys)&&(identical(other.pendingOcrNotice, pendingOcrNotice) || other.pendingOcrNotice == pendingOcrNotice)&&(identical(other.linkedUrl, linkedUrl) || other.linkedUrl == linkedUrl)&&(identical(other.linkedContentStatus, linkedContentStatus) || other.linkedContentStatus == linkedContentStatus));
}


@override
int get hashCode => Object.hashAll([runtimeType,promptLength,status,generatingStep,curatedPost,const DeepCollectionEquality().hash(historyStack),const DeepCollectionEquality().hash(recentInputs),errorMessage,suggestedFallbackProvider,rateLimitWaitMessage,validationMessage,pendingInput,isResearchModeEnabled,const DeepCollectionEquality().hash(searchSources),researchStatus,researchMessage,researchQuery,const DeepCollectionEquality().hash(researchSources),researchCredits,researchDigest,showTitle,uppercaseTitle,showHashtags,showSource,twitterExtractionUrl,isExtractingImage,keepStructure,convertUkTimes,isEditMode,const DeepCollectionEquality().hash(selectedPillIds),isFromShare,fallbackNotice,titleRewriteNotice,pendingCardData,pendingTemplate,const DeepCollectionEquality().hash(pendingOcrLowConfidenceKeys),pendingOcrNotice,linkedUrl,linkedContentStatus]);

@override
String toString() {
  return 'GenerateUiState(promptLength: $promptLength, status: $status, generatingStep: $generatingStep, curatedPost: $curatedPost, historyStack: $historyStack, recentInputs: $recentInputs, errorMessage: $errorMessage, suggestedFallbackProvider: $suggestedFallbackProvider, rateLimitWaitMessage: $rateLimitWaitMessage, validationMessage: $validationMessage, pendingInput: $pendingInput, isResearchModeEnabled: $isResearchModeEnabled, searchSources: $searchSources, researchStatus: $researchStatus, researchMessage: $researchMessage, researchQuery: $researchQuery, researchSources: $researchSources, researchCredits: $researchCredits, researchDigest: $researchDigest, showTitle: $showTitle, uppercaseTitle: $uppercaseTitle, showHashtags: $showHashtags, showSource: $showSource, twitterExtractionUrl: $twitterExtractionUrl, isExtractingImage: $isExtractingImage, keepStructure: $keepStructure, convertUkTimes: $convertUkTimes, isEditMode: $isEditMode, selectedPillIds: $selectedPillIds, isFromShare: $isFromShare, fallbackNotice: $fallbackNotice, titleRewriteNotice: $titleRewriteNotice, pendingCardData: $pendingCardData, pendingTemplate: $pendingTemplate, pendingOcrLowConfidenceKeys: $pendingOcrLowConfidenceKeys, pendingOcrNotice: $pendingOcrNotice, linkedUrl: $linkedUrl, linkedContentStatus: $linkedContentStatus)';
}


}

/// @nodoc
abstract mixin class $GenerateUiStateCopyWith<$Res>  {
  factory $GenerateUiStateCopyWith(GenerateUiState value, $Res Function(GenerateUiState) _then) = _$GenerateUiStateCopyWithImpl;
@useResult
$Res call({
 PromptLength promptLength, GenerateState status, GeneratingStep generatingStep, CuratedPost? curatedPost, List<String> historyStack, List<String> recentInputs, String? errorMessage, AiProvider? suggestedFallbackProvider, String? rateLimitWaitMessage, String? validationMessage, String? pendingInput, bool isResearchModeEnabled, List<String> searchSources, ResearchStatus researchStatus, String? researchMessage, String? researchQuery, List<ResearchSource> researchSources, int researchCredits, String? researchDigest, bool showTitle, bool uppercaseTitle, bool showHashtags, bool showSource, String? twitterExtractionUrl, bool isExtractingImage, bool keepStructure, bool convertUkTimes, bool isEditMode, Set<String> selectedPillIds, bool isFromShare, String? fallbackNotice, String? titleRewriteNotice, CardData? pendingCardData, CardTemplate? pendingTemplate, Set<String> pendingOcrLowConfidenceKeys, String? pendingOcrNotice, String linkedUrl, LinkedContentStatus linkedContentStatus
});


$CardDataCopyWith<$Res>? get pendingCardData;

}
/// @nodoc
class _$GenerateUiStateCopyWithImpl<$Res>
    implements $GenerateUiStateCopyWith<$Res> {
  _$GenerateUiStateCopyWithImpl(this._self, this._then);

  final GenerateUiState _self;
  final $Res Function(GenerateUiState) _then;

/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? promptLength = null,Object? status = null,Object? generatingStep = null,Object? curatedPost = freezed,Object? historyStack = null,Object? recentInputs = null,Object? errorMessage = freezed,Object? suggestedFallbackProvider = freezed,Object? rateLimitWaitMessage = freezed,Object? validationMessage = freezed,Object? pendingInput = freezed,Object? isResearchModeEnabled = null,Object? searchSources = null,Object? researchStatus = null,Object? researchMessage = freezed,Object? researchQuery = freezed,Object? researchSources = null,Object? researchCredits = null,Object? researchDigest = freezed,Object? showTitle = null,Object? uppercaseTitle = null,Object? showHashtags = null,Object? showSource = null,Object? twitterExtractionUrl = freezed,Object? isExtractingImage = null,Object? keepStructure = null,Object? convertUkTimes = null,Object? isEditMode = null,Object? selectedPillIds = null,Object? isFromShare = null,Object? fallbackNotice = freezed,Object? titleRewriteNotice = freezed,Object? pendingCardData = freezed,Object? pendingTemplate = freezed,Object? pendingOcrLowConfidenceKeys = null,Object? pendingOcrNotice = freezed,Object? linkedUrl = null,Object? linkedContentStatus = null,}) {
  return _then(GenerateUiState(
promptLength: null == promptLength ? _self.promptLength : promptLength // ignore: cast_nullable_to_non_nullable
as PromptLength,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as GenerateState,generatingStep: null == generatingStep ? _self.generatingStep : generatingStep // ignore: cast_nullable_to_non_nullable
as GeneratingStep,curatedPost: freezed == curatedPost ? _self.curatedPost : curatedPost // ignore: cast_nullable_to_non_nullable
as CuratedPost?,historyStack: null == historyStack ? _self.historyStack : historyStack // ignore: cast_nullable_to_non_nullable
as List<String>,recentInputs: null == recentInputs ? _self.recentInputs : recentInputs // ignore: cast_nullable_to_non_nullable
as List<String>,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,suggestedFallbackProvider: freezed == suggestedFallbackProvider ? _self.suggestedFallbackProvider : suggestedFallbackProvider // ignore: cast_nullable_to_non_nullable
as AiProvider?,rateLimitWaitMessage: freezed == rateLimitWaitMessage ? _self.rateLimitWaitMessage : rateLimitWaitMessage // ignore: cast_nullable_to_non_nullable
as String?,validationMessage: freezed == validationMessage ? _self.validationMessage : validationMessage // ignore: cast_nullable_to_non_nullable
as String?,pendingInput: freezed == pendingInput ? _self.pendingInput : pendingInput // ignore: cast_nullable_to_non_nullable
as String?,isResearchModeEnabled: null == isResearchModeEnabled ? _self.isResearchModeEnabled : isResearchModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,searchSources: null == searchSources ? _self.searchSources : searchSources // ignore: cast_nullable_to_non_nullable
as List<String>,researchStatus: null == researchStatus ? _self.researchStatus : researchStatus // ignore: cast_nullable_to_non_nullable
as ResearchStatus,researchMessage: freezed == researchMessage ? _self.researchMessage : researchMessage // ignore: cast_nullable_to_non_nullable
as String?,researchQuery: freezed == researchQuery ? _self.researchQuery : researchQuery // ignore: cast_nullable_to_non_nullable
as String?,researchSources: null == researchSources ? _self.researchSources : researchSources // ignore: cast_nullable_to_non_nullable
as List<ResearchSource>,researchCredits: null == researchCredits ? _self.researchCredits : researchCredits // ignore: cast_nullable_to_non_nullable
as int,researchDigest: freezed == researchDigest ? _self.researchDigest : researchDigest // ignore: cast_nullable_to_non_nullable
as String?,showTitle: null == showTitle ? _self.showTitle : showTitle // ignore: cast_nullable_to_non_nullable
as bool,uppercaseTitle: null == uppercaseTitle ? _self.uppercaseTitle : uppercaseTitle // ignore: cast_nullable_to_non_nullable
as bool,showHashtags: null == showHashtags ? _self.showHashtags : showHashtags // ignore: cast_nullable_to_non_nullable
as bool,showSource: null == showSource ? _self.showSource : showSource // ignore: cast_nullable_to_non_nullable
as bool,twitterExtractionUrl: freezed == twitterExtractionUrl ? _self.twitterExtractionUrl : twitterExtractionUrl // ignore: cast_nullable_to_non_nullable
as String?,isExtractingImage: null == isExtractingImage ? _self.isExtractingImage : isExtractingImage // ignore: cast_nullable_to_non_nullable
as bool,keepStructure: null == keepStructure ? _self.keepStructure : keepStructure // ignore: cast_nullable_to_non_nullable
as bool,convertUkTimes: null == convertUkTimes ? _self.convertUkTimes : convertUkTimes // ignore: cast_nullable_to_non_nullable
as bool,isEditMode: null == isEditMode ? _self.isEditMode : isEditMode // ignore: cast_nullable_to_non_nullable
as bool,selectedPillIds: null == selectedPillIds ? _self.selectedPillIds : selectedPillIds // ignore: cast_nullable_to_non_nullable
as Set<String>,isFromShare: null == isFromShare ? _self.isFromShare : isFromShare // ignore: cast_nullable_to_non_nullable
as bool,fallbackNotice: freezed == fallbackNotice ? _self.fallbackNotice : fallbackNotice // ignore: cast_nullable_to_non_nullable
as String?,titleRewriteNotice: freezed == titleRewriteNotice ? _self.titleRewriteNotice : titleRewriteNotice // ignore: cast_nullable_to_non_nullable
as String?,pendingCardData: freezed == pendingCardData ? _self.pendingCardData : pendingCardData // ignore: cast_nullable_to_non_nullable
as CardData?,pendingTemplate: freezed == pendingTemplate ? _self.pendingTemplate : pendingTemplate // ignore: cast_nullable_to_non_nullable
as CardTemplate?,pendingOcrLowConfidenceKeys: null == pendingOcrLowConfidenceKeys ? _self.pendingOcrLowConfidenceKeys : pendingOcrLowConfidenceKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,pendingOcrNotice: freezed == pendingOcrNotice ? _self.pendingOcrNotice : pendingOcrNotice // ignore: cast_nullable_to_non_nullable
as String?,linkedUrl: null == linkedUrl ? _self.linkedUrl : linkedUrl // ignore: cast_nullable_to_non_nullable
as String,linkedContentStatus: null == linkedContentStatus ? _self.linkedContentStatus : linkedContentStatus // ignore: cast_nullable_to_non_nullable
as LinkedContentStatus,
  ));
}
/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CardDataCopyWith<$Res>? get pendingCardData {
    if (_self.pendingCardData == null) {
    return null;
  }

  return $CardDataCopyWith<$Res>(_self.pendingCardData!, (value) {
    return _then(_self.copyWith(pendingCardData: value));
  });
}
}


/// Adds pattern-matching-related methods to [GenerateUiState].
extension GenerateUiStatePatterns on GenerateUiState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _GenerateUiState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _GenerateUiState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _GenerateUiState value)  $default,){
final _that = this;
switch (_that) {
case _GenerateUiState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _GenerateUiState value)?  $default,){
final _that = this;
switch (_that) {
case _GenerateUiState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PromptLength promptLength,  GenerateState status,  GeneratingStep generatingStep,  CuratedPost? curatedPost,  List<String> historyStack,  List<String> recentInputs,  String? errorMessage,  AiProvider? suggestedFallbackProvider,  String? rateLimitWaitMessage,  String? validationMessage,  String? pendingInput,  bool isResearchModeEnabled,  List<String> searchSources,  ResearchStatus researchStatus,  String? researchMessage,  String? researchQuery,  List<ResearchSource> researchSources,  int researchCredits,  String? researchDigest,  bool showTitle,  bool uppercaseTitle,  bool showHashtags,  bool showSource,  String? twitterExtractionUrl,  bool isExtractingImage,  bool keepStructure,  bool convertUkTimes,  bool isEditMode,  Set<String> selectedPillIds,  bool isFromShare,  String? fallbackNotice,  String? titleRewriteNotice,  CardData? pendingCardData,  CardTemplate? pendingTemplate,  Set<String> pendingOcrLowConfidenceKeys,  String? pendingOcrNotice,  String linkedUrl,  LinkedContentStatus linkedContentStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _GenerateUiState() when $default != null:
return $default(_that.promptLength,_that.status,_that.generatingStep,_that.curatedPost,_that.historyStack,_that.recentInputs,_that.errorMessage,_that.suggestedFallbackProvider,_that.rateLimitWaitMessage,_that.validationMessage,_that.pendingInput,_that.isResearchModeEnabled,_that.searchSources,_that.researchStatus,_that.researchMessage,_that.researchQuery,_that.researchSources,_that.researchCredits,_that.researchDigest,_that.showTitle,_that.uppercaseTitle,_that.showHashtags,_that.showSource,_that.twitterExtractionUrl,_that.isExtractingImage,_that.keepStructure,_that.convertUkTimes,_that.isEditMode,_that.selectedPillIds,_that.isFromShare,_that.fallbackNotice,_that.titleRewriteNotice,_that.pendingCardData,_that.pendingTemplate,_that.pendingOcrLowConfidenceKeys,_that.pendingOcrNotice,_that.linkedUrl,_that.linkedContentStatus);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PromptLength promptLength,  GenerateState status,  GeneratingStep generatingStep,  CuratedPost? curatedPost,  List<String> historyStack,  List<String> recentInputs,  String? errorMessage,  AiProvider? suggestedFallbackProvider,  String? rateLimitWaitMessage,  String? validationMessage,  String? pendingInput,  bool isResearchModeEnabled,  List<String> searchSources,  ResearchStatus researchStatus,  String? researchMessage,  String? researchQuery,  List<ResearchSource> researchSources,  int researchCredits,  String? researchDigest,  bool showTitle,  bool uppercaseTitle,  bool showHashtags,  bool showSource,  String? twitterExtractionUrl,  bool isExtractingImage,  bool keepStructure,  bool convertUkTimes,  bool isEditMode,  Set<String> selectedPillIds,  bool isFromShare,  String? fallbackNotice,  String? titleRewriteNotice,  CardData? pendingCardData,  CardTemplate? pendingTemplate,  Set<String> pendingOcrLowConfidenceKeys,  String? pendingOcrNotice,  String linkedUrl,  LinkedContentStatus linkedContentStatus)  $default,) {final _that = this;
switch (_that) {
case _GenerateUiState():
return $default(_that.promptLength,_that.status,_that.generatingStep,_that.curatedPost,_that.historyStack,_that.recentInputs,_that.errorMessage,_that.suggestedFallbackProvider,_that.rateLimitWaitMessage,_that.validationMessage,_that.pendingInput,_that.isResearchModeEnabled,_that.searchSources,_that.researchStatus,_that.researchMessage,_that.researchQuery,_that.researchSources,_that.researchCredits,_that.researchDigest,_that.showTitle,_that.uppercaseTitle,_that.showHashtags,_that.showSource,_that.twitterExtractionUrl,_that.isExtractingImage,_that.keepStructure,_that.convertUkTimes,_that.isEditMode,_that.selectedPillIds,_that.isFromShare,_that.fallbackNotice,_that.titleRewriteNotice,_that.pendingCardData,_that.pendingTemplate,_that.pendingOcrLowConfidenceKeys,_that.pendingOcrNotice,_that.linkedUrl,_that.linkedContentStatus);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PromptLength promptLength,  GenerateState status,  GeneratingStep generatingStep,  CuratedPost? curatedPost,  List<String> historyStack,  List<String> recentInputs,  String? errorMessage,  AiProvider? suggestedFallbackProvider,  String? rateLimitWaitMessage,  String? validationMessage,  String? pendingInput,  bool isResearchModeEnabled,  List<String> searchSources,  ResearchStatus researchStatus,  String? researchMessage,  String? researchQuery,  List<ResearchSource> researchSources,  int researchCredits,  String? researchDigest,  bool showTitle,  bool uppercaseTitle,  bool showHashtags,  bool showSource,  String? twitterExtractionUrl,  bool isExtractingImage,  bool keepStructure,  bool convertUkTimes,  bool isEditMode,  Set<String> selectedPillIds,  bool isFromShare,  String? fallbackNotice,  String? titleRewriteNotice,  CardData? pendingCardData,  CardTemplate? pendingTemplate,  Set<String> pendingOcrLowConfidenceKeys,  String? pendingOcrNotice,  String linkedUrl,  LinkedContentStatus linkedContentStatus)?  $default,) {final _that = this;
switch (_that) {
case _GenerateUiState() when $default != null:
return $default(_that.promptLength,_that.status,_that.generatingStep,_that.curatedPost,_that.historyStack,_that.recentInputs,_that.errorMessage,_that.suggestedFallbackProvider,_that.rateLimitWaitMessage,_that.validationMessage,_that.pendingInput,_that.isResearchModeEnabled,_that.searchSources,_that.researchStatus,_that.researchMessage,_that.researchQuery,_that.researchSources,_that.researchCredits,_that.researchDigest,_that.showTitle,_that.uppercaseTitle,_that.showHashtags,_that.showSource,_that.twitterExtractionUrl,_that.isExtractingImage,_that.keepStructure,_that.convertUkTimes,_that.isEditMode,_that.selectedPillIds,_that.isFromShare,_that.fallbackNotice,_that.titleRewriteNotice,_that.pendingCardData,_that.pendingTemplate,_that.pendingOcrLowConfidenceKeys,_that.pendingOcrNotice,_that.linkedUrl,_that.linkedContentStatus);case _:
  return null;

}
}

}

/// @nodoc


class _GenerateUiState extends GenerateUiState {
  const _GenerateUiState({this.promptLength = PromptLength.medium, this.status = GenerateState.idle, this.generatingStep = GeneratingStep.idle, this.curatedPost,  List<String> historyStack = const [],  List<String> recentInputs = const [], this.errorMessage, this.suggestedFallbackProvider, this.rateLimitWaitMessage, this.validationMessage, this.pendingInput, this.isResearchModeEnabled = false,  List<String> searchSources = const [], this.researchStatus = ResearchStatus.off, this.researchMessage, this.researchQuery,  List<ResearchSource> researchSources = const [], this.researchCredits = 0, this.researchDigest, this.showTitle = true, this.uppercaseTitle = false, this.showHashtags = true, this.showSource = true, this.twitterExtractionUrl, this.isExtractingImage = false, this.keepStructure = false, this.convertUkTimes = true, this.isEditMode = false,  Set<String> selectedPillIds = const <String>{}, this.isFromShare = false, this.fallbackNotice, this.titleRewriteNotice, this.pendingCardData, this.pendingTemplate,  Set<String> pendingOcrLowConfidenceKeys = const <String>{}, this.pendingOcrNotice, this.linkedUrl = '', this.linkedContentStatus = LinkedContentStatus.none}): _historyStack = historyStack,_recentInputs = recentInputs,_searchSources = searchSources,_researchSources = researchSources,_selectedPillIds = selectedPillIds,_pendingOcrLowConfidenceKeys = pendingOcrLowConfidenceKeys,super._();
  

@override@JsonKey() final  PromptLength promptLength;
@override@JsonKey() final  GenerateState status;
@override@JsonKey() final  GeneratingStep generatingStep;
@override final  CuratedPost? curatedPost;
 final  List<String> _historyStack;
@override@JsonKey() List<String> get historyStack {
  if (_historyStack is EqualUnmodifiableListView) return _historyStack;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_historyStack);
}

 final  List<String> _recentInputs;
@override@JsonKey() List<String> get recentInputs {
  if (_recentInputs is EqualUnmodifiableListView) return _recentInputs;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_recentInputs);
}

@override final  String? errorMessage;
@override final  AiProvider? suggestedFallbackProvider;
@override final  String? rateLimitWaitMessage;
@override final  String? validationMessage;
@override final  String? pendingInput;
@override@JsonKey() final  bool isResearchModeEnabled;
 final  List<String> _searchSources;
@override@JsonKey() List<String> get searchSources {
  if (_searchSources is EqualUnmodifiableListView) return _searchSources;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_searchSources);
}

@override@JsonKey() final  ResearchStatus researchStatus;
@override final  String? researchMessage;
@override final  String? researchQuery;
 final  List<ResearchSource> _researchSources;
@override@JsonKey() List<ResearchSource> get researchSources {
  if (_researchSources is EqualUnmodifiableListView) return _researchSources;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_researchSources);
}

@override@JsonKey() final  int researchCredits;
@override final  String? researchDigest;
@override@JsonKey() final  bool showTitle;
@override@JsonKey() final  bool uppercaseTitle;
@override@JsonKey() final  bool showHashtags;
@override@JsonKey() final  bool showSource;
@override final  String? twitterExtractionUrl;
@override@JsonKey() final  bool isExtractingImage;
@override@JsonKey() final  bool keepStructure;
@override@JsonKey() final  bool convertUkTimes;
@override@JsonKey() final  bool isEditMode;
 final  Set<String> _selectedPillIds;
@override@JsonKey() Set<String> get selectedPillIds {
  if (_selectedPillIds is EqualUnmodifiableSetView) return _selectedPillIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_selectedPillIds);
}

@override@JsonKey() final  bool isFromShare;
@override final  String? fallbackNotice;
/// Explains why a title style could not be applied naturally/truthfully
/// and a grounded fallback title was used instead. Cleared on the next
/// rewrite, manual title edit, undo, reset or error.
@override final  String? titleRewriteNotice;
/// Local-OCR handoff to Card Studio. Set only when the user explicitly
/// chose a local OCR engine; never produced by the cloud chain.
@override final  CardData? pendingCardData;
@override final  CardTemplate? pendingTemplate;
 final  Set<String> _pendingOcrLowConfidenceKeys;
@override@JsonKey() Set<String> get pendingOcrLowConfidenceKeys {
  if (_pendingOcrLowConfidenceKeys is EqualUnmodifiableSetView) return _pendingOcrLowConfidenceKeys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableSetView(_pendingOcrLowConfidenceKeys);
}

@override final  String? pendingOcrNotice;
/// Outcome of fetching content linked inside the pasted text
/// (`LINKED CONTENT` appended blocks): the final resolved URL of the
/// first appended block, and whether anything was appended, the fetch
/// failed (text-only generation), or no link was involved.
@override@JsonKey() final  String linkedUrl;
@override@JsonKey() final  LinkedContentStatus linkedContentStatus;

/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$GenerateUiStateCopyWith<_GenerateUiState> get copyWith => __$GenerateUiStateCopyWithImpl<_GenerateUiState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _GenerateUiState&&(identical(other.promptLength, promptLength) || other.promptLength == promptLength)&&(identical(other.status, status) || other.status == status)&&(identical(other.generatingStep, generatingStep) || other.generatingStep == generatingStep)&&(identical(other.curatedPost, curatedPost) || other.curatedPost == curatedPost)&&const DeepCollectionEquality().equals(other._historyStack, _historyStack)&&const DeepCollectionEquality().equals(other._recentInputs, _recentInputs)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.suggestedFallbackProvider, suggestedFallbackProvider) || other.suggestedFallbackProvider == suggestedFallbackProvider)&&(identical(other.rateLimitWaitMessage, rateLimitWaitMessage) || other.rateLimitWaitMessage == rateLimitWaitMessage)&&(identical(other.validationMessage, validationMessage) || other.validationMessage == validationMessage)&&(identical(other.pendingInput, pendingInput) || other.pendingInput == pendingInput)&&(identical(other.isResearchModeEnabled, isResearchModeEnabled) || other.isResearchModeEnabled == isResearchModeEnabled)&&const DeepCollectionEquality().equals(other._searchSources, _searchSources)&&(identical(other.researchStatus, researchStatus) || other.researchStatus == researchStatus)&&(identical(other.researchMessage, researchMessage) || other.researchMessage == researchMessage)&&(identical(other.researchQuery, researchQuery) || other.researchQuery == researchQuery)&&const DeepCollectionEquality().equals(other._researchSources, _researchSources)&&(identical(other.researchCredits, researchCredits) || other.researchCredits == researchCredits)&&(identical(other.researchDigest, researchDigest) || other.researchDigest == researchDigest)&&(identical(other.showTitle, showTitle) || other.showTitle == showTitle)&&(identical(other.uppercaseTitle, uppercaseTitle) || other.uppercaseTitle == uppercaseTitle)&&(identical(other.showHashtags, showHashtags) || other.showHashtags == showHashtags)&&(identical(other.showSource, showSource) || other.showSource == showSource)&&(identical(other.twitterExtractionUrl, twitterExtractionUrl) || other.twitterExtractionUrl == twitterExtractionUrl)&&(identical(other.isExtractingImage, isExtractingImage) || other.isExtractingImage == isExtractingImage)&&(identical(other.keepStructure, keepStructure) || other.keepStructure == keepStructure)&&(identical(other.convertUkTimes, convertUkTimes) || other.convertUkTimes == convertUkTimes)&&(identical(other.isEditMode, isEditMode) || other.isEditMode == isEditMode)&&const DeepCollectionEquality().equals(other._selectedPillIds, _selectedPillIds)&&(identical(other.isFromShare, isFromShare) || other.isFromShare == isFromShare)&&(identical(other.fallbackNotice, fallbackNotice) || other.fallbackNotice == fallbackNotice)&&(identical(other.titleRewriteNotice, titleRewriteNotice) || other.titleRewriteNotice == titleRewriteNotice)&&(identical(other.pendingCardData, pendingCardData) || other.pendingCardData == pendingCardData)&&(identical(other.pendingTemplate, pendingTemplate) || other.pendingTemplate == pendingTemplate)&&const DeepCollectionEquality().equals(other._pendingOcrLowConfidenceKeys, _pendingOcrLowConfidenceKeys)&&(identical(other.pendingOcrNotice, pendingOcrNotice) || other.pendingOcrNotice == pendingOcrNotice)&&(identical(other.linkedUrl, linkedUrl) || other.linkedUrl == linkedUrl)&&(identical(other.linkedContentStatus, linkedContentStatus) || other.linkedContentStatus == linkedContentStatus));
}


@override
int get hashCode => Object.hashAll([runtimeType,promptLength,status,generatingStep,curatedPost,const DeepCollectionEquality().hash(_historyStack),const DeepCollectionEquality().hash(_recentInputs),errorMessage,suggestedFallbackProvider,rateLimitWaitMessage,validationMessage,pendingInput,isResearchModeEnabled,const DeepCollectionEquality().hash(_searchSources),researchStatus,researchMessage,researchQuery,const DeepCollectionEquality().hash(_researchSources),researchCredits,researchDigest,showTitle,uppercaseTitle,showHashtags,showSource,twitterExtractionUrl,isExtractingImage,keepStructure,convertUkTimes,isEditMode,const DeepCollectionEquality().hash(_selectedPillIds),isFromShare,fallbackNotice,titleRewriteNotice,pendingCardData,pendingTemplate,const DeepCollectionEquality().hash(_pendingOcrLowConfidenceKeys),pendingOcrNotice,linkedUrl,linkedContentStatus]);

@override
String toString() {
  return 'GenerateUiState(promptLength: $promptLength, status: $status, generatingStep: $generatingStep, curatedPost: $curatedPost, historyStack: $historyStack, recentInputs: $recentInputs, errorMessage: $errorMessage, suggestedFallbackProvider: $suggestedFallbackProvider, rateLimitWaitMessage: $rateLimitWaitMessage, validationMessage: $validationMessage, pendingInput: $pendingInput, isResearchModeEnabled: $isResearchModeEnabled, searchSources: $searchSources, researchStatus: $researchStatus, researchMessage: $researchMessage, researchQuery: $researchQuery, researchSources: $researchSources, researchCredits: $researchCredits, researchDigest: $researchDigest, showTitle: $showTitle, uppercaseTitle: $uppercaseTitle, showHashtags: $showHashtags, showSource: $showSource, twitterExtractionUrl: $twitterExtractionUrl, isExtractingImage: $isExtractingImage, keepStructure: $keepStructure, convertUkTimes: $convertUkTimes, isEditMode: $isEditMode, selectedPillIds: $selectedPillIds, isFromShare: $isFromShare, fallbackNotice: $fallbackNotice, titleRewriteNotice: $titleRewriteNotice, pendingCardData: $pendingCardData, pendingTemplate: $pendingTemplate, pendingOcrLowConfidenceKeys: $pendingOcrLowConfidenceKeys, pendingOcrNotice: $pendingOcrNotice, linkedUrl: $linkedUrl, linkedContentStatus: $linkedContentStatus)';
}


}

/// @nodoc
abstract mixin class _$GenerateUiStateCopyWith<$Res> implements $GenerateUiStateCopyWith<$Res> {
  factory _$GenerateUiStateCopyWith(_GenerateUiState value, $Res Function(_GenerateUiState) _then) = __$GenerateUiStateCopyWithImpl;
@override @useResult
$Res call({
 PromptLength promptLength, GenerateState status, GeneratingStep generatingStep, CuratedPost? curatedPost, List<String> historyStack, List<String> recentInputs, String? errorMessage, AiProvider? suggestedFallbackProvider, String? rateLimitWaitMessage, String? validationMessage, String? pendingInput, bool isResearchModeEnabled, List<String> searchSources, ResearchStatus researchStatus, String? researchMessage, String? researchQuery, List<ResearchSource> researchSources, int researchCredits, String? researchDigest, bool showTitle, bool uppercaseTitle, bool showHashtags, bool showSource, String? twitterExtractionUrl, bool isExtractingImage, bool keepStructure, bool convertUkTimes, bool isEditMode, Set<String> selectedPillIds, bool isFromShare, String? fallbackNotice, String? titleRewriteNotice, CardData? pendingCardData, CardTemplate? pendingTemplate, Set<String> pendingOcrLowConfidenceKeys, String? pendingOcrNotice, String linkedUrl, LinkedContentStatus linkedContentStatus
});


@override $CardDataCopyWith<$Res>? get pendingCardData;

}
/// @nodoc
class __$GenerateUiStateCopyWithImpl<$Res>
    implements _$GenerateUiStateCopyWith<$Res> {
  __$GenerateUiStateCopyWithImpl(this._self, this._then);

  final _GenerateUiState _self;
  final $Res Function(_GenerateUiState) _then;

/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? promptLength = null,Object? status = null,Object? generatingStep = null,Object? curatedPost = freezed,Object? historyStack = null,Object? recentInputs = null,Object? errorMessage = freezed,Object? suggestedFallbackProvider = freezed,Object? rateLimitWaitMessage = freezed,Object? validationMessage = freezed,Object? pendingInput = freezed,Object? isResearchModeEnabled = null,Object? searchSources = null,Object? researchStatus = null,Object? researchMessage = freezed,Object? researchQuery = freezed,Object? researchSources = null,Object? researchCredits = null,Object? researchDigest = freezed,Object? showTitle = null,Object? uppercaseTitle = null,Object? showHashtags = null,Object? showSource = null,Object? twitterExtractionUrl = freezed,Object? isExtractingImage = null,Object? keepStructure = null,Object? convertUkTimes = null,Object? isEditMode = null,Object? selectedPillIds = null,Object? isFromShare = null,Object? fallbackNotice = freezed,Object? titleRewriteNotice = freezed,Object? pendingCardData = freezed,Object? pendingTemplate = freezed,Object? pendingOcrLowConfidenceKeys = null,Object? pendingOcrNotice = freezed,Object? linkedUrl = null,Object? linkedContentStatus = null,}) {
  return _then(_GenerateUiState(
promptLength: null == promptLength ? _self.promptLength : promptLength // ignore: cast_nullable_to_non_nullable
as PromptLength,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as GenerateState,generatingStep: null == generatingStep ? _self.generatingStep : generatingStep // ignore: cast_nullable_to_non_nullable
as GeneratingStep,curatedPost: freezed == curatedPost ? _self.curatedPost : curatedPost // ignore: cast_nullable_to_non_nullable
as CuratedPost?,historyStack: null == historyStack ? _self._historyStack : historyStack // ignore: cast_nullable_to_non_nullable
as List<String>,recentInputs: null == recentInputs ? _self._recentInputs : recentInputs // ignore: cast_nullable_to_non_nullable
as List<String>,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,suggestedFallbackProvider: freezed == suggestedFallbackProvider ? _self.suggestedFallbackProvider : suggestedFallbackProvider // ignore: cast_nullable_to_non_nullable
as AiProvider?,rateLimitWaitMessage: freezed == rateLimitWaitMessage ? _self.rateLimitWaitMessage : rateLimitWaitMessage // ignore: cast_nullable_to_non_nullable
as String?,validationMessage: freezed == validationMessage ? _self.validationMessage : validationMessage // ignore: cast_nullable_to_non_nullable
as String?,pendingInput: freezed == pendingInput ? _self.pendingInput : pendingInput // ignore: cast_nullable_to_non_nullable
as String?,isResearchModeEnabled: null == isResearchModeEnabled ? _self.isResearchModeEnabled : isResearchModeEnabled // ignore: cast_nullable_to_non_nullable
as bool,searchSources: null == searchSources ? _self._searchSources : searchSources // ignore: cast_nullable_to_non_nullable
as List<String>,researchStatus: null == researchStatus ? _self.researchStatus : researchStatus // ignore: cast_nullable_to_non_nullable
as ResearchStatus,researchMessage: freezed == researchMessage ? _self.researchMessage : researchMessage // ignore: cast_nullable_to_non_nullable
as String?,researchQuery: freezed == researchQuery ? _self.researchQuery : researchQuery // ignore: cast_nullable_to_non_nullable
as String?,researchSources: null == researchSources ? _self._researchSources : researchSources // ignore: cast_nullable_to_non_nullable
as List<ResearchSource>,researchCredits: null == researchCredits ? _self.researchCredits : researchCredits // ignore: cast_nullable_to_non_nullable
as int,researchDigest: freezed == researchDigest ? _self.researchDigest : researchDigest // ignore: cast_nullable_to_non_nullable
as String?,showTitle: null == showTitle ? _self.showTitle : showTitle // ignore: cast_nullable_to_non_nullable
as bool,uppercaseTitle: null == uppercaseTitle ? _self.uppercaseTitle : uppercaseTitle // ignore: cast_nullable_to_non_nullable
as bool,showHashtags: null == showHashtags ? _self.showHashtags : showHashtags // ignore: cast_nullable_to_non_nullable
as bool,showSource: null == showSource ? _self.showSource : showSource // ignore: cast_nullable_to_non_nullable
as bool,twitterExtractionUrl: freezed == twitterExtractionUrl ? _self.twitterExtractionUrl : twitterExtractionUrl // ignore: cast_nullable_to_non_nullable
as String?,isExtractingImage: null == isExtractingImage ? _self.isExtractingImage : isExtractingImage // ignore: cast_nullable_to_non_nullable
as bool,keepStructure: null == keepStructure ? _self.keepStructure : keepStructure // ignore: cast_nullable_to_non_nullable
as bool,convertUkTimes: null == convertUkTimes ? _self.convertUkTimes : convertUkTimes // ignore: cast_nullable_to_non_nullable
as bool,isEditMode: null == isEditMode ? _self.isEditMode : isEditMode // ignore: cast_nullable_to_non_nullable
as bool,selectedPillIds: null == selectedPillIds ? _self._selectedPillIds : selectedPillIds // ignore: cast_nullable_to_non_nullable
as Set<String>,isFromShare: null == isFromShare ? _self.isFromShare : isFromShare // ignore: cast_nullable_to_non_nullable
as bool,fallbackNotice: freezed == fallbackNotice ? _self.fallbackNotice : fallbackNotice // ignore: cast_nullable_to_non_nullable
as String?,titleRewriteNotice: freezed == titleRewriteNotice ? _self.titleRewriteNotice : titleRewriteNotice // ignore: cast_nullable_to_non_nullable
as String?,pendingCardData: freezed == pendingCardData ? _self.pendingCardData : pendingCardData // ignore: cast_nullable_to_non_nullable
as CardData?,pendingTemplate: freezed == pendingTemplate ? _self.pendingTemplate : pendingTemplate // ignore: cast_nullable_to_non_nullable
as CardTemplate?,pendingOcrLowConfidenceKeys: null == pendingOcrLowConfidenceKeys ? _self._pendingOcrLowConfidenceKeys : pendingOcrLowConfidenceKeys // ignore: cast_nullable_to_non_nullable
as Set<String>,pendingOcrNotice: freezed == pendingOcrNotice ? _self.pendingOcrNotice : pendingOcrNotice // ignore: cast_nullable_to_non_nullable
as String?,linkedUrl: null == linkedUrl ? _self.linkedUrl : linkedUrl // ignore: cast_nullable_to_non_nullable
as String,linkedContentStatus: null == linkedContentStatus ? _self.linkedContentStatus : linkedContentStatus // ignore: cast_nullable_to_non_nullable
as LinkedContentStatus,
  ));
}

/// Create a copy of GenerateUiState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CardDataCopyWith<$Res>? get pendingCardData {
    if (_self.pendingCardData == null) {
    return null;
  }

  return $CardDataCopyWith<$Res>(_self.pendingCardData!, (value) {
    return _then(_self.copyWith(pendingCardData: value));
  });
}
}

// dart format on
