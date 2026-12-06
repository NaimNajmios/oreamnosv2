import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/data/models/ai_provider.dart';
import 'package:oreamnos/domain/models/card_workflow_config.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

/// Configures the Generate → Card workflow: how the template is chosen
/// (main provider by default, or a cheap AI classifier), which provider
/// extracts the card JSON, and how over-long content is refined.
///
/// Works on a local draft copy; Save persists the whole configuration.
class CardWorkflowDialog extends ConsumerStatefulWidget {
  const CardWorkflowDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const CardWorkflowDialog(),
    );
  }

  @override
  ConsumerState<CardWorkflowDialog> createState() => _CardWorkflowDialogState();
}

class _CardWorkflowDialogState extends ConsumerState<CardWorkflowDialog> {
  late CardWorkflowConfig _draft;
  late final TextEditingController _modelCtrl;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(settingsViewModelProvider).cardWorkflow;
    _modelCtrl = TextEditingController(text: _draft.classifierModelId);
  }

  @override
  void dispose() {
    _modelCtrl.dispose();
    super.dispose();
  }

  String _classifyLabel(CardClassifyMode mode) => switch (mode) {
    CardClassifyMode.cheapAiFirst => 'Cheap AI → fallback → main provider',
    CardClassifyMode.mainProvider => 'Main provider only (recommended)',
    CardClassifyMode.off => 'Off (manual template)',
  };

  String _extractionLabel(CardExtractionMode mode) => switch (mode) {
    CardExtractionMode.mainFirst => 'Main provider first',
    CardExtractionMode.cheapFirst => 'Cheap provider first',
  };

  String _refineLabel(CardRefineMode mode) => switch (mode) {
    CardRefineMode.off => 'Off',
    CardRefineMode.local => 'Local fit only (free)',
    CardRefineMode.localAndAi => 'Local fit + AI polish',
  };

  Widget _section(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        child,
      ],
    );
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    border: const OutlineInputBorder(),
    isDense: true,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Card workflow'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'When a generated post opens in Card Studio, the template '
                'is picked automatically, the card JSON is extracted, then '
                'refined to fit. By default the provider that generated '
                'the post also classifies it; switch to a cheap AI '
                'classifier to save main-provider calls.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Template classification',
                DropdownButtonFormField<CardClassifyMode>(
                  initialValue: _draft.classifyMode,
                  decoration: _dec('Classification strategy'),
                  items: [
                    for (final mode in CardClassifyMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(_classifyLabel(mode)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(
                      () => _draft = _draft.copyWith(classifyMode: value),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Cheap classifier provider',
                DropdownButtonFormField<AiProvider>(
                  initialValue: _draft.classifierProvider,
                  decoration: _dec('Classifier provider'),
                  items: [
                    for (final provider in AiProvider.values)
                      DropdownMenuItem(
                        value: provider,
                        child: Text(provider.displayName),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(
                      () => _draft = _draft.copyWith(classifierProvider: value),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                controller: _modelCtrl,
                decoration: _dec(
                  'Classifier model override',
                  hint: 'Empty = provider default',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Fallback provider',
                DropdownButtonFormField<AiProvider>(
                  initialValue: _draft.fallbackProvider,
                  decoration: _dec('Fallback provider'),
                  items: [
                    for (final provider in AiProvider.values)
                      DropdownMenuItem(
                        value: provider,
                        child: Text(provider.displayName),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(
                      () => _draft = _draft.copyWith(fallbackProvider: value),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Extraction provider',
                DropdownButtonFormField<CardExtractionMode>(
                  initialValue: _draft.extractionMode,
                  decoration: _dec('Card JSON extraction'),
                  items: [
                    for (final mode in CardExtractionMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(_extractionLabel(mode)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(
                      () => _draft = _draft.copyWith(extractionMode: value),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Refine long content',
                DropdownButtonFormField<CardRefineMode>(
                  initialValue: _draft.refineMode,
                  decoration: _dec('Fit-to-card refinement'),
                  items: [
                    for (final mode in CardRefineMode.values)
                      DropdownMenuItem(
                        value: mode,
                        child: Text(_refineLabel(mode)),
                      ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _draft = _draft.copyWith(refineMode: value));
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _section(
                'Post length sent to card AI',
                DropdownButtonFormField<int>(
                  initialValue: _draft.inputMaxChars,
                  decoration: _dec('Input cap'),
                  items: const [
                    DropdownMenuItem(
                      value: 6000,
                      child: Text('Short · 6k chars'),
                    ),
                    DropdownMenuItem(
                      value: 12000,
                      child: Text('Standard · 12k chars'),
                    ),
                    DropdownMenuItem(
                      value: 24000,
                      child: Text('Long · 24k chars'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(
                      () => _draft = _draft.copyWith(inputMaxChars: value),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Providers without an API key are skipped automatically. '
                'Add keys under AI Provider above.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () async {
            final config = _draft.copyWith(
              classifierModelId: _modelCtrl.text.trim(),
            );
            await ref
                .read(settingsViewModelProvider.notifier)
                .setCardWorkflowConfig(config);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
