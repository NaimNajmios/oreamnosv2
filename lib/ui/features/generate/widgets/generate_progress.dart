import 'package:oreamnos/ui/core/widgets/enhanced_loading_card.dart';

import '../view_models/generate_state.dart';
import '../view_models/generate_view_model.dart';

/// Maps the view-model state to the single loading stage the whole screen
/// renders. Used by the progress card and the sticky action bar so they can
/// never disagree about what the pipeline is doing.
LoadingStage loadingStageFor(GenerateUiState state) {
  if (state.status == GenerateState.researching) {
    return LoadingStage.researching;
  }
  if (state.generatingStep == GeneratingStep.scraping) {
    return LoadingStage.readingLink;
  }
  return LoadingStage.writing;
}

String loadingTitleFor(GenerateUiState state) => EnhancedLoadingCard.titleFor(
  loadingStageFor(state),
  notice: state.fallbackNotice,
);

String loadingSubtitleFor(GenerateUiState state) =>
    EnhancedLoadingCard.subtitleFor(
      loadingStageFor(state),
      notice: state.fallbackNotice,
    );
