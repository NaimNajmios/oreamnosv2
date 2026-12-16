import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_switch.dart';
import 'package:oreamnos/ui/features/settings/views/widgets/model_selection_dialog.dart';
import 'package:oreamnos/ui/features/settings/views/widgets/provider_selection_dialog.dart';
import 'package:oreamnos/ui/features/settings/views/widgets/tavily_api_key_dialog.dart';
import 'package:oreamnos/ui/features/settings/views/widgets/tone_selection_dialog.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

import '../view_models/generate_view_model.dart';
import 'research_status_line.dart';

/// One destination for everything that changes how a post is generated.
/// Replaces the old collapsed accordion + provider line + separate tune icon.
class GenerateOptionsSheet extends ConsumerWidget {
  const GenerateOptionsSheet({super.key, required this.isGenerating});

  final bool isGenerating;

  static Future<void> show(BuildContext context, {required bool isGenerating}) {
    return showModalBottomSheet<void>(
      context: context,
      // Keep the sheet above the shell's floating navigation overlay.
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppSpacing.radiusXl),
        ),
      ),
      builder: (context) => GenerateOptionsSheet(isGenerating: isGenerating),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final ui = ref.watch(generateViewModelProvider);
    final notifier = ref.read(generateViewModelProvider.notifier);
    final settings = ref.watch(settingsViewModelProvider);
    final disabled = isGenerating;

    final providerLabel = settings.selectedProvider.displayName;
    final modelLabel = (settings.selectedModel?.isNotEmpty ?? false)
        ? settings.selectedModel!
        : settings.selectedProvider.defaultModelId;
    final toneLabel = settings.toneMode.isEmpty
        ? 'Balanced'
        : settings.toneMode[0].toUpperCase() + settings.toneMode.substring(1);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.82,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.maxContentWidth,
          ),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.base,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
                vertical: AppSpacing.base,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outline.withValues(alpha: 0.4),
                        borderRadius: AppSpacing.borderRadiusPill,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.base),
                  Text(
                    'AI & options',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Applies to the next generation',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.base),
                  const Divider(height: 1),
                  _optionTile(
                    theme,
                    icon: Icons.smart_toy_outlined,
                    title: 'Provider',
                    value: providerLabel,
                    subtitle: 'Choose the AI engine',
                    enabled: !disabled,
                    onTap: () => ProviderSelectionDialog.show(context),
                  ),
                  _optionTile(
                    theme,
                    icon: Icons.model_training_outlined,
                    title: 'Model',
                    value: modelLabel,
                    subtitle: 'Model used by $providerLabel',
                    enabled: !disabled,
                    onTap: () => ModelSelectionDialog.show(
                      context,
                      settings.selectedProvider,
                    ),
                  ),
                  _optionTile(
                    theme,
                    icon: Icons.tune_rounded,
                    title: 'Tone',
                    value: toneLabel,
                    subtitle: 'Writing style of the caption',
                    enabled: !disabled,
                    onTap: () => ToneSelectionDialog.show(context),
                  ),
                  const Divider(height: 1),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Length',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  SegmentedButton<PromptLength>(
                    segments: const [
                      ButtonSegment(
                        value: PromptLength.short,
                        label: Text('Short'),
                      ),
                      ButtonSegment(
                        value: PromptLength.medium,
                        label: Text('Medium'),
                      ),
                      ButtonSegment(
                        value: PromptLength.long,
                        label: Text('Long'),
                      ),
                    ],
                    selected: {ui.promptLength},
                    onSelectionChanged: disabled
                        ? null
                        : (set) => notifier.setPromptLength(set.first),
                    style: SegmentedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      minimumSize: const Size(0, 44),
                      textStyle: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.all(
                          Radius.circular(AppSpacing.radiusPill),
                        ),
                      ),
                    ),
                  ),
                  const Divider(height: 1),
                  _switchTile(
                    theme,
                    icon: Icons.travel_explore_rounded,
                    title: 'Web research',
                    subtitle: 'Adds verified context (uses Tavily credits)',
                    value: ui.isResearchModeEnabled,
                    enabled: !disabled,
                    onChanged: (_) => notifier.toggleResearchMode(),
                    below: ui.isResearchModeEnabled
                        ? Padding(
                            padding: const EdgeInsets.only(top: AppSpacing.xs),
                            child: ResearchStatusLine(
                              viewModel: ui,
                              hasTavilyKey:
                                  settings.tavilyApiKey?.isNotEmpty ?? false,
                              isGenerating: disabled,
                            ),
                          )
                        : null,
                  ),
                  if (!ui.isResearchModeEnabled &&
                      !(settings.tavilyApiKey?.isNotEmpty ?? false))
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => TavilyApiKeyDialog.show(context),
                        child: const Text('Add a Tavily key'),
                      ),
                    ),
                  _switchTile(
                    theme,
                    icon: Icons.format_align_left_rounded,
                    title: 'Keep Structure',
                    subtitle: "Preserve the article's layout",
                    value: ui.keepStructure,
                    enabled: !disabled,
                    onChanged: (_) => notifier.toggleKeepStructure(),
                  ),
                  _switchTile(
                    theme,
                    icon: Icons.schedule_rounded,
                    title: 'Convert UK times',
                    subtitle: 'Shows kick-off times in Malaysia time (MYT)',
                    value: ui.convertUkTimes,
                    enabled: !disabled,
                    onChanged: (_) => notifier.toggleConvertUkTimes(),
                  ),
                  const Divider(height: 1),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop();
                        context.push(RoutePaths.settings);
                      },
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('Advanced settings'),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  AppButton(
                    label: 'Done',
                    height: 48,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionTile(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: AppSpacing.borderRadiusLg,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$value · $subtitle',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _switchTile(
    ThemeData theme, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required bool enabled,
    required ValueChanged<bool> onChanged,
    Widget? below,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.85,
                child: AppSwitch(
                  value: value,
                  onChanged: enabled ? onChanged : null,
                ),
              ),
            ],
          ),
          ?below,
        ],
      ),
    );
  }
}
