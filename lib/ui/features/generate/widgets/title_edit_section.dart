import 'package:flutter/material.dart';

import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_chip.dart';
import 'package:oreamnos/ui/core/widgets/app_input.dart';
import 'package:oreamnos/ui/core/widgets/curated_post_sections.dart';

IconData iconForTitleRewriteStyle(TitleRewriteStyle style) => switch (style) {
  TitleRewriteStyle.faithful => Icons.refresh_rounded,
  TitleRewriteStyle.engaging => Icons.local_fire_department_outlined,
  TitleRewriteStyle.clickbait => Icons.bolt_rounded,
  TitleRewriteStyle.question => Icons.help_outline_rounded,
};

/// The generated title with its two *separate* actions attached:
///
/// - pencil ([TitleBlock.onEditTitle]) edits the title **inline**, in
///   place, with the body still visible below;
/// - sparkles ([TitleBlock.onRewriteTitle]) expands the AI style chips
///   inline under the title — no modal sheet, no manual field.
///
/// Owning this state locally (instead of a shared bottom sheet) is the
/// point: the two flows can never be confused for one destination again.
/// Key this widget by the post's identity at the call site so an
/// in-progress edit/style row resets when the post changes underneath it
/// (undo, rewrite, regenerate).
class TitleEditSection extends StatefulWidget {
  const TitleEditSection({
    super.key,
    required this.title,
    required this.bodyMarkdown,
    required this.visible,
    required this.uppercase,
    required this.isGenerating,
    required this.onSaveTitle,
    required this.onRewriteStyle,
    this.rewriteNotice,
  });

  final String title;
  final String bodyMarkdown;
  final bool visible;
  final bool uppercase;
  final bool isGenerating;

  /// Inline explanation shown when a style could not be applied naturally
  /// and a grounded fallback title was used instead.
  final String? rewriteNotice;

  /// Persists a hand-typed title (already trimmed, non-empty).
  final ValueChanged<String> onSaveTitle;

  /// Runs an AI style rewrite; completes when the attempt settles.
  final Future<void> Function(TitleRewriteStyle style) onRewriteStyle;

  @override
  State<TitleEditSection> createState() => _TitleEditSectionState();
}

class _TitleEditSectionState extends State<TitleEditSection> {
  bool _editing = false;
  bool _showStyles = false;
  TextEditingController? _controller;

  bool get _canRewrite =>
      !widget.isGenerating && widget.bodyMarkdown.trim().isNotEmpty;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  void _onTitleChanged() {
    if (mounted) setState(() {});
  }

  void _startEdit() {
    final controller = TextEditingController(text: widget.title)
      ..selection = TextSelection.fromPosition(
        TextPosition(offset: widget.title.length),
      )
      ..addListener(_onTitleChanged);
    setState(() {
      _controller = controller;
      _editing = true;
      _showStyles = false;
    });
  }

  void _closeEditor() {
    _controller?.removeListener(_onTitleChanged);
    _controller?.dispose();
    _controller = null;
    if (mounted) {
      setState(() => _editing = false);
    }
  }

  void _saveEdit() {
    final trimmed = _controller?.text.trim() ?? '';
    if (trimmed.isEmpty) return;
    _closeEditor();
    widget.onSaveTitle(trimmed);
  }

  void _toggleStyles() {
    if (_editing) _closeEditor();
    setState(() => _showStyles = !_showStyles);
  }

  Future<void> _onStyleTap(TitleRewriteStyle style) async {
    setState(() => _showStyles = false);
    await widget.onRewriteStyle(style);
  }

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.shouldReduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    final controller = _controller;
    final canSave = controller != null && controller.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitleBlock(
          title: widget.title,
          visible: widget.visible,
          uppercase: widget.uppercase,
          showTitleActions: widget.visible,
          onEditTitle: widget.isGenerating ? null : _startEdit,
          onRewriteTitle: _canRewrite ? _toggleStyles : null,
        ),
        if ((widget.rewriteNotice ?? '').trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    widget.rewriteNotice!.trim(),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: (_editing && controller != null)
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppInput(
                        controller: controller,
                        hint: 'Post headline',
                        maxLines: 2,
                        autofocus: true,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        children: [
                          Text(
                            '${controller.text.trim().length}/100',
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _closeEditor,
                            child: const Text('Cancel'),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          AppButton(
                            label: 'Save',
                            height: 40,
                            onPressed: canSave ? _saveEdit : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
        AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topLeft,
          child: (_showStyles && !_editing)
              ? Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final style in TitleRewriteStyle.values)
                        AppChip(
                          label: style.label,
                          icon: iconForTitleRewriteStyle(style),
                          selected: false,
                          onTap: widget.isGenerating
                              ? null
                              : () => _onStyleTap(style),
                        ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}
