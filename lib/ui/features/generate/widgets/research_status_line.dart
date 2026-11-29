import 'package:flutter/material.dart';

import 'package:oreamnos/domain/models/research_context.dart';

import '../view_models/generate_state.dart';

/// Compact status for the Tavily toggle. Shared by the options sheet and the
/// result view so the two never describe the same research differently.
class ResearchStatusLine extends StatelessWidget {
  const ResearchStatusLine({
    super.key,
    required this.viewModel,
    required this.hasTavilyKey,
    required this.isGenerating,
    this.onRetry,
  });

  final GenerateUiState viewModel;
  final bool hasTavilyKey;
  final bool isGenerating;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = viewModel.researchStatus;
    final isError = status == ResearchStatus.failed;
    final color = isError
        ? theme.colorScheme.error
        : theme.colorScheme.onSurfaceVariant;

    final icon = switch (status) {
      ResearchStatus.searching => Icons.sync_rounded,
      ResearchStatus.ok => Icons.check_circle_outline_rounded,
      ResearchStatus.empty => Icons.search_off_rounded,
      ResearchStatus.failed => Icons.error_outline_rounded,
      ResearchStatus.unconfigured => Icons.key_off_outlined,
      ResearchStatus.cancelled => Icons.stop_circle_outlined,
      ResearchStatus.off => Icons.info_outline_rounded,
    };

    final text = switch (status) {
      ResearchStatus.searching => 'Searching the web…',
      ResearchStatus.ok =>
        '${viewModel.researchSources.length} source(s) used'
            '${viewModel.researchCredits > 0 ? ' · ${viewModel.researchCredits} credits' : ''}',
      ResearchStatus.empty =>
        viewModel.researchMessage ?? 'No relevant sources found',
      ResearchStatus.failed => viewModel.researchMessage ?? 'Web search failed',
      ResearchStatus.unconfigured =>
        'Add a Tavily key in Settings to use web research',
      ResearchStatus.cancelled => 'Research cancelled',
      ResearchStatus.off =>
        hasTavilyKey
            ? 'Ready · runs only while this toggle is on'
            : 'Add a Tavily key in Settings',
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(color: color),
          ),
        ),
        if (!isGenerating &&
            onRetry != null &&
            (status == ResearchStatus.failed ||
                status == ResearchStatus.empty ||
                status == ResearchStatus.cancelled))
          TextButton(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Retry',
              style: theme.textTheme.labelSmall?.copyWith(color: color),
            ),
          ),
      ],
    );
  }
}
