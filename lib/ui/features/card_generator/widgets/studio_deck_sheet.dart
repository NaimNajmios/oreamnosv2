import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/card_field.dart';
import 'package:oreamnos/domain/models/card_field_registry.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/services/card_data_normalizer.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/kickoff_mark.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_view_model.dart';

import 'studio_deck_lists.dart';

/// Studio Deck — bottom-sheet field editor for the sealed CardData model.
///
/// Generic over [CardFieldRegistry.fieldsFor]: renders every editable
/// (non-list, non-bool) field for the selected template with char counters,
/// MISSING amber chips + dashed borders for blank required fields, and
/// per-field AI polish via [CardGeneratorViewModel.rewriteDynamicField].
/// Template switching reuses cached extraction via [CardGeneratorViewModel.setTemplate].
class StudioDeckSheet extends ConsumerStatefulWidget {
  const StudioDeckSheet({super.key});

  static Future<void> show(BuildContext context) {
    Haptics.selectionClick();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const StudioDeckSheet(),
    );
  }

  @override
  ConsumerState<StudioDeckSheet> createState() => _StudioDeckSheetState();
}

class _StudioDeckSheetState extends ConsumerState<StudioDeckSheet> {
  /// Toggled by tapping the coverage subtitle; blank fields get an amber
  /// highlight wash so they can be found in a long deck.
  bool _highlightBlanks = false;

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(
      cardGeneratorViewModelProvider.select(
        (s) => (
          brief: s.brief,
          cardData: s.cardData,
          isExtracting: s.isExtracting,
          isRewriting: s.isRewriting,
          missingFields: s.missingFields,
          lockedFields: s.lockedFields,
          trimmedFields: s.trimmedFields,
          ocrNotice: s.ocrNotice,
          rewriteError: s.rewriteError,
          selectedTemplate: s.selectedTemplate,
        ),
      ),
    );
    final notifier = ref.read(cardGeneratorViewModelProvider.notifier);
    final theme = Theme.of(context);
    final fields = CardFieldRegistry.fieldsFor(state.selectedTemplate);
    final json = state.cardData?.toJson() ?? const {};
    final editable = fields
        .where(
          (f) => f.type != CardFieldType.list && f.type != CardFieldType.bool_,
        )
        .toList();
    // Blank required fields count as missing even before AI extraction runs
    // (no brief / no API key yet) — blank slots hide on export either way.
    // Single blank definition lives in CardDataNormalizer.isBlankValue.
    bool isBlank(String key) => CardDataNormalizer.isBlankValue(json[key]);

    final blankRequired = editable
        .where((f) => f.required && isBlank(f.key))
        .map((f) => f.key)
        .toSet();
    final missingCount = {...state.missingFields, ...blankRequired}.length;
    final blankOptionalCount = editable
        .where((f) => !f.required && isBlank(f.key))
        .length;
    final filledCount =
        editable.length - blankRequired.length - blankOptionalCount;
    final trimmedCount = editable
        .where((f) => state.trimmedFields.contains(f.key))
        .length;
    const groups = ['primary', 'secondary', 'optional'];

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          if (state.ocrNotice != null)
            Container(
              margin: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: AppSpacing.borderRadiusSm,
                border: Border.all(color: Colors.amber.shade700),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      state.ocrNotice!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Studio Deck',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      GestureDetector(
                        key: const ValueKey('deck-coverage-hint'),
                        behavior: HitTestBehavior.opaque,
                        onTap: (missingCount > 0 || blankOptionalCount > 0)
                            ? () => setState(
                                () => _highlightBlanks = !_highlightBlanks,
                              )
                            : null,
                        child: Text(
                          (missingCount == 0
                                  ? (blankOptionalCount == 0
                                        ? 'All fields filled'
                                        : '$filledCount/${editable.length} filled · '
                                              '$blankOptionalCount optional blank — '
                                              'the source post may simply lack that data')
                                  : '$missingCount missing field${missingCount == 1 ? '' : 's'} — blank slots hide on export') +
                              (trimmedCount > 0
                                  ? ' · $trimmedCount trimmed'
                                  : '') +
                              (missingCount > 0 || blankOptionalCount > 0
                                  ? (_highlightBlanks
                                        ? ' · highlighting blanks'
                                        : ' · tap to highlight blanks')
                                  : ''),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: missingCount == 0
                                ? theme.colorScheme.primary
                                : Colors.amber.shade700,
                            fontWeight: missingCount == 0
                                ? FontWeight.w500
                                : FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (missingCount > 0)
                  Container(
                    margin: const EdgeInsets.only(right: 4),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.amber.shade600),
                    ),
                    child: Text(
                      '$missingCount MISSING',
                      style: TextStyle(
                        color: Colors.amber.shade800,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Center(child: KickoffDotsDivider()),
          ),
          // Template switcher (cached re-extraction via setTemplate).
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: CardTemplate.all.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final t = CardTemplate.all[i];
                final selected = t == state.selectedTemplate;
                return ChoiceChip(
                  label: Text(t.displayName),
                  selected: selected,
                  onSelected: (_) {
                    if (!selected) {
                      Haptics.selectionClick();
                      notifier.setTemplate(t);
                    }
                  },
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: state.isExtracting
                            ? null
                            : () => notifier.regenerateAllFields(),
                        icon: state.isExtracting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(
                          state.isExtracting
                              ? 'Regenerating…'
                              : 'AI Rewrite All',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed:
                            state.isExtracting ||
                                (blankRequired.isEmpty &&
                                    blankOptionalCount == 0)
                            ? null
                            : () => notifier.fillGaps(),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text(
                          'Fill gaps (${blankRequired.length + blankOptionalCount})',
                        ),
                      ),
                    ),
                  ],
                ),
                if (trimmedCount > 0) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: state.isExtracting
                        ? null
                        : () async {
                            final brief = state.brief;
                            if (brief == null) return;
                            final apiKey = await getIt<PreferencesService>()
                                .getApiKey(brief.provider);
                            if (apiKey == null || apiKey.isEmpty) return;
                            Haptics.lightImpact();
                            await notifier.shortenTrimmedFields(
                              provider: brief.provider,
                              modelId: brief.modelId,
                              apiKey: apiKey,
                            );
                          },
                    icon: const Icon(
                      Icons.auto_fix_high_rounded,
                      size: 18,
                      color: Colors.amber,
                    ),
                    label: Text('Shorten trimmed fields ($trimmedCount)'),
                  ),
                ],
                const SizedBox(height: 12),
                for (final group in groups)
                  if (editable.any((f) => f.group == group)) ...[
                    _GroupHeader(label: group),
                    for (final field in editable.where((f) => f.group == group))
                      _DeckField(
                        field: field,
                        initialValue: () {
                          final raw = json[field.key];
                          final s = raw == null ? '' : raw.toString();
                          return CardDataNormalizer.cleanValue(s);
                        }(),
                        isMissing:
                            state.missingFields.contains(field.key) ||
                            (field.required && isBlank(field.key)),
                        isBlankOptional: !field.required && isBlank(field.key),
                        highlightBlank:
                            _highlightBlanks &&
                            (state.missingFields.contains(field.key) ||
                                isBlank(field.key)),
                        isTrimmed: state.trimmedFields.contains(field.key),
                        isLocked: state.lockedFields.contains(field.key),
                        onToggleLock: () =>
                            notifier.toggleLockedField(field.key),
                        isRewriting: state.isRewriting(field.key),
                        onChanged: (v) =>
                            notifier.updateCardField(field.key, v),
                        onRewrite: () async {
                          final brief = state.brief;
                          if (brief == null) return;
                          final apiKey = await getIt<PreferencesService>()
                              .getApiKey(brief.provider);
                          if (apiKey == null || apiKey.isEmpty) return;
                          Haptics.lightImpact();
                          await notifier.rewriteDynamicField(
                            fieldKey: field.key,
                            provider: brief.provider,
                            modelId: brief.modelId,
                            apiKey: apiKey,
                            shortenToFit: state.trimmedFields.contains(
                              field.key,
                            ),
                            maxChars: field.maxChars > 0
                                ? field.maxChars
                                : null,
                          );
                        },
                      ),
                  ],
                for (final field in fields.where(
                  (f) => f.type == CardFieldType.list,
                ))
                  DeckListSection(
                    key: ValueKey(
                      'decklist_${state.selectedTemplate.name}_${field.key}',
                    ),
                    template: state.selectedTemplate,
                    field: field,
                  ),
                for (final field in fields.where(
                  (f) => f.type == CardFieldType.bool_,
                ))
                  SwitchListTile(
                    title: Text(field.label),
                    subtitle: field.aiHint != null ? Text(field.aiHint!) : null,
                    value:
                        (json[field.key] as bool?) ??
                        (json[field.key].toString().toLowerCase() == 'true'),
                    onChanged: (v) => notifier.setCardBoolField(field.key, v),
                    contentPadding: EdgeInsets.zero,
                  ),
                if (state.rewriteError != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    state.rewriteError!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
              color: theme.colorScheme.primary.withValues(alpha: 0.8),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Divider(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              height: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _DeckField extends StatefulWidget {
  const _DeckField({
    required this.field,
    required this.initialValue,
    required this.isMissing,
    required this.isBlankOptional,
    required this.highlightBlank,
    required this.isTrimmed,
    required this.isLocked,
    required this.onToggleLock,
    required this.isRewriting,
    required this.onChanged,
    required this.onRewrite,
  });

  final CardFieldDescriptor field;
  final String initialValue;
  final bool isMissing;
  final bool isBlankOptional;

  /// Deck-level "highlight blanks" was tapped and this field is blank.
  final bool highlightBlank;
  final bool isTrimmed;
  final bool isLocked;
  final VoidCallback onToggleLock;
  final bool isRewriting;
  final ValueChanged<String> onChanged;
  final VoidCallback onRewrite;

  @override
  State<_DeckField> createState() => _DeckFieldState();
}

class _DeckFieldState extends State<_DeckField> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void didUpdateWidget(_DeckField old) {
    super.didUpdateWidget(old);
    if (old.initialValue != widget.initialValue &&
        !FocusScope.of(context).hasFocus) {
      _ctrl.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWarn = widget.isMissing && widget.field.required;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        key: widget.highlightBlank
            ? ValueKey('deck-highlight-${widget.field.key}')
            : null,
        decoration: widget.highlightBlank
            ? BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.08),
                borderRadius: AppSpacing.borderRadiusSm,
                border: Border.all(color: Colors.amber.shade600, width: 1.2),
              )
            : null,
        padding: widget.highlightBlank
            ? const EdgeInsets.all(6)
            : EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.field.required
                        ? '${widget.field.label} *'
                        : widget.field.label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isWarn
                          ? Colors.amber.shade800
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                if (widget.isBlankOptional && !isWarn)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    child: Text(
                      'BLANK',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                if (widget.isTrimmed)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: Colors.amber.shade600),
                    ),
                    child: Text(
                      'TRIMMED',
                      style: TextStyle(
                        color: Colors.amber.shade800,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                IconButton(
                  icon: Icon(
                    widget.isLocked
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                    size: 18,
                  ),
                  tooltip: widget.isLocked
                      ? 'Unlock field'
                      : 'Lock field (kept by Rewrite All / Fill gaps)',
                  onPressed: widget.onToggleLock,
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                ),
                if (isWarn)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.amber.shade600,
                        style: BorderStyle.solid,
                      ),
                    ),
                    child: Text(
                      'MISSING',
                      style: TextStyle(
                        color: Colors.amber.shade800,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            // Advisory counter (no maxLength hard cap): an AI-filled value
            // over the registry budget must stay visible and turn red, not be
            // silently truncated on first edit.
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _ctrl,
              builder: (context, value, _) {
                final effectiveMax = widget.field.maxChars > 0
                    ? widget.field.maxChars
                    : 120;
                final isOverLimit = value.text.length > effectiveMax;
                return TextField(
                  controller: _ctrl,
                  maxLines: widget.field.maxChars > 60 ? 3 : 1,
                  minLines: 1,
                  decoration: InputDecoration(
                    hintText: widget.field.aiHint ?? 'Tap to fill',
                    counterText: '${value.text.length}/$effectiveMax',
                    counterStyle: theme.textTheme.bodySmall?.copyWith(
                      color: isOverLimit
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                      fontWeight: isOverLimit ? FontWeight.w700 : null,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: isWarn
                        ? Colors.amber.withValues(alpha: 0.08)
                        : theme.colorScheme.surfaceContainerHighest.withValues(
                            alpha: 0.35,
                          ),
                    border: OutlineInputBorder(
                      borderRadius: AppSpacing.borderRadiusSm,
                      borderSide: BorderSide(
                        color: isWarn
                            ? Colors.amber.shade600
                            : theme.colorScheme.outline,
                        style: isWarn ? BorderStyle.solid : BorderStyle.solid,
                        width: isWarn ? 1.5 : 1.0,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppSpacing.borderRadiusSm,
                      borderSide: BorderSide(
                        color: isWarn
                            ? Colors.amber.shade600
                            : theme.colorScheme.outline.withValues(alpha: 0.7),
                        width: isWarn ? 1.5 : 1.0,
                      ),
                    ),
                    suffixIcon: widget.isRewriting
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          )
                        : IconButton(
                            icon: Icon(
                              widget.isTrimmed
                                  ? Icons.auto_fix_high_rounded
                                  : Icons.auto_awesome_rounded,
                              size: 18,
                              color: widget.isTrimmed
                                  ? Colors.amber.shade800
                                  : null,
                            ),
                            tooltip: widget.isTrimmed
                                ? 'Shorten to fit'
                                : 'AI Polish',
                            onPressed: widget.onRewrite,
                          ),
                  ),
                  onChanged: widget.onChanged,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
