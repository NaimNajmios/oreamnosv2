import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/app_snackbar.dart';
import 'package:oreamnos/domain/models/curated_post.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';
import 'package:oreamnos/ui/core/widgets/curated_post_sections.dart';
import 'package:oreamnos/ui/core/widgets/source_attribution_card.dart';
import 'package:oreamnos/ui/core/widgets/typewriter_markdown.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';

/// Full-screen distraction-free reading mode — now with drag-dismiss + persistent textSize.
class ReadingModeScreen extends ConsumerStatefulWidget {
  const ReadingModeScreen({
    super.key,
    required this.content,
    this.curatedPost,
    this.uppercaseTitle = false,
  });

  final String content;
  final CuratedPost? curatedPost;
  final bool uppercaseTitle;

  @override
  ConsumerState<ReadingModeScreen> createState() => _ReadingModeScreenState();
}

class _ReadingModeScreenState extends ConsumerState<ReadingModeScreen>
    with SingleTickerProviderStateMixin {
  double _dragOffset = 0;
  double _opacity = 1.0;

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragOffset += details.delta.dy;
      if (_dragOffset < 0) _dragOffset = 0;
      _opacity = (1 - (_dragOffset / 300)).clamp(0.0, 1.0);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (_dragOffset > 120) {
      Haptics.lightImpact();
      context.pop();
    } else if (_dragOffset > 0) {
      // Spring snap-back in the kickoff cardMove language.
      final startOffset = _dragOffset;
      final startOpacity = _opacity;
      final reduceMotion = AppMotion.shouldReduceMotion(context);
      if (reduceMotion) {
        setState(() {
          _dragOffset = 0;
          _opacity = 1.0;
        });
        return;
      }
      final controller = AnimationController(
        vsync: this,
        duration: AppMotion.cardMove,
      );
      final curve = CurvedAnimation(
        parent: controller,
        curve: AppMotion.curveCardMove,
      );
      controller.addListener(() {
        if (!mounted) return;
        final t = curve.value;
        setState(() {
          _dragOffset = startOffset * (1 - t);
          _opacity = startOpacity + (1.0 - startOpacity) * t;
        });
      });
      controller.forward().then((_) => controller.dispose());
    }
  }

  TextScaler _composedTextScaler(BuildContext context, double textSize) {
    final system = MediaQuery.textScalerOf(context);
    final systemFactor = (system.scale(16) / 16).clamp(0.8, 2.0);
    final userFactor = textSize / 16.0;
    return TextScaler.linear((systemFactor * userFactor).clamp(0.8, 3.0));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = ref.watch(settingsViewModelProvider);

    final textSize = state.readingTextSize;

    return Scaffold(
      backgroundColor: theme.colorScheme.surface.withValues(alpha: _opacity),
      body: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: Opacity(
          opacity: _opacity,
          child: SafeArea(
            child: Stack(
              children: [
                // Drag handle — dismissal gesture stays out of the scroll
                // view so long posts scroll normally.
                Positioned(
                  top: 2,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: _onVerticalDragUpdate,
                      onVerticalDragEnd: _onVerticalDragEnd,
                      child: Container(
                        width: 56,
                        height: 48,
                        alignment: Alignment.center,
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.25,
                            ),
                            borderRadius: AppSpacing.borderRadiusPill,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // Centered Reading Column — scaled by persistent textSize (12-24, default 16)
                Center(
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: _composedTextScaler(context, textSize),
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.huge + AppSpacing.base,
                          AppSpacing.xl,
                          100,
                        ),
                        child: widget.curatedPost != null
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TitleBlock(
                                    title: widget.curatedPost!.title,
                                    uppercase: widget.uppercaseTitle,
                                  ),
                                  BodyBlock(
                                    bodyMarkdown:
                                        widget.curatedPost!.bodyMarkdown,
                                  ),
                                  if (widget
                                      .curatedPost!
                                      .hashtags
                                      .isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.base),
                                    HashtagChips(
                                      hashtags: widget.curatedPost!.hashtags,
                                    ),
                                  ],
                                  if (!widget.curatedPost!.source.isEmpty) ...[
                                    const SizedBox(height: AppSpacing.base),
                                    SourceAttributionCard(
                                      source: widget.curatedPost!.source,
                                    ),
                                  ],
                                ],
                              )
                            : TypewriterMarkdown(data: widget.content),
                      ).animate().fadeIn(duration: AppMotion.transitionSpec),
                    ),
                  ),
                ),
                // Text Size Controls (persistent 12-24)
                Positioned(
                  top: AppSpacing.base,
                  left: AppSpacing.base,
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    borderRadius: AppSpacing.borderRadiusPill,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.text_decrease_rounded,
                            size: 18,
                          ),
                          tooltip: 'Decrease text size',
                          onPressed: () {
                            Haptics.selectionClick();
                            final next = (textSize - 1).clamp(12.0, 24.0);
                            ref
                                .read(settingsViewModelProvider.notifier)
                                .setReadingTextSize(next);
                          },
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                        ),
                        Text(
                          '${textSize.toInt()}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.text_increase_rounded,
                            size: 18,
                          ),
                          tooltip: 'Increase text size',
                          onPressed: () {
                            Haptics.selectionClick();
                            final next = (textSize + 1).clamp(12.0, 24.0);
                            ref
                                .read(settingsViewModelProvider.notifier)
                                .setReadingTextSize(next);
                          },
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Top Floating Close Button
                Positioned(
                  top: AppSpacing.base,
                  right: AppSpacing.base,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () {
                        Haptics.lightImpact();
                        context.pop();
                      },
                      borderRadius: AppSpacing.borderRadiusPill,
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.colorScheme.outline,
                            width: 1,
                          ),
                          boxShadow: AppSpacing.softShadow(
                            theme.brightness == Brightness.dark,
                          ),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 20,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                ),
                // Bottom Floating Actions (Copy & Share)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: AppSpacing.xl,
                  child: Center(
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      borderRadius: AppSpacing.borderRadiusPill,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: widget.content),
                              );
                              if (context.mounted) {
                                AppSnackBar.showSuccess(
                                  context,
                                  'Copied to clipboard',
                                );
                              }
                            },
                            icon: const Icon(
                              Icons.content_copy_rounded,
                              size: 18,
                            ),
                            label: const Text('Copy'),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.onSurface,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 20,
                            color: theme.colorScheme.outline,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                          ),
                          TextButton.icon(
                            onPressed: () {
                              Haptics.lightImpact();
                              // ignore: deprecated_member_use
                              Share.share(widget.content);
                            },
                            icon: const Icon(Icons.share_rounded, size: 18),
                            label: const Text('Share'),
                            style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
