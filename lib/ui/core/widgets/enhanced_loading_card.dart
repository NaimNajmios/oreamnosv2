import 'package:flutter/material.dart';
import 'package:oreamnos/config/theme/app_colors.dart';
import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/ui/core/widgets/kickoff_loading_indicator.dart';

import 'app_card.dart';

/// The real pipeline step shown by the loading card.
///
/// Copy is deliberately plain-language. "Serene Editorial" is an internal
/// design-system name and must never be presented to the user.
enum LoadingStage { readingLink, researching, writing, polishing, scanning }

class EnhancedLoadingCard extends StatefulWidget {
  const EnhancedLoadingCard({super.key, required this.stage, this.notice});

  /// The actual step the generation pipeline is currently in.
  final LoadingStage stage;

  /// A transient status such as a rate-limit fallback. When present it becomes
  /// the title and suppresses the stage subtitle, so the two can never
  /// contradict each other.
  final String? notice;

  /// Single source of truth for progress copy. Other surfaces (the sticky
  /// action bar, the collapsed source summary) use these so a single
  /// generation can never show two contradictory descriptions of itself.
  static String titleFor(LoadingStage stage, {String? notice}) {
    if (notice != null && notice.trim().isNotEmpty) return notice;
    return switch (stage) {
      LoadingStage.readingLink => 'Reading your link…',
      LoadingStage.researching => 'Researching with AI…',
      LoadingStage.writing => 'Writing your post…',
      LoadingStage.polishing => 'Polishing your card…',
      LoadingStage.scanning => 'Reading the screenshot…',
    };
  }

  static String subtitleFor(LoadingStage stage, {String? notice}) {
    if (notice != null && notice.trim().isNotEmpty) {
      return 'Still working — this can take a moment.';
    }
    return switch (stage) {
      LoadingStage.readingLink =>
        'Fetching the page and pulling out the article text.',
      LoadingStage.researching =>
        'Gathering extra context to make the post sharper.',
      LoadingStage.writing =>
        'Turning the source into a ready-to-publish caption.',
      LoadingStage.polishing => 'Tidying up the layout and text.',
      LoadingStage.scanning =>
        'Preparing the image and recognising match stats on your device.',
    };
  }

  @override
  State<EnhancedLoadingCard> createState() => _EnhancedLoadingCardState();
}

class _EnhancedLoadingCardState extends State<EnhancedLoadingCard>
    with TickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    // Gentle breathing motion only; there is no fake progress sweep. Real
    // requests can take up to ~90s, so any percentage would be a lie that
    // strands the user at "Finalizing…" for most of the wait.
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.06).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    // Not started here: reduced-motion/test suppression is a MediaQuery
    // concern, evaluated in didChangeDependencies below.
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  void _syncPulse() {
    if (AppMotion.shouldSuppressAmbient(context)) {
      // Never tick under reduced motion — a stopped controller at rest
      // (value 0 -> Tween begin 1.0) leaves no per-frame listener work.
      _pulseController
        ..stop()
        ..reset();
    } else if (!_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String get _title =>
      EnhancedLoadingCard.titleFor(widget.stage, notice: widget.notice);

  String get _subtitle =>
      EnhancedLoadingCard.subtitleFor(widget.stage, notice: widget.notice);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final foregroundColor = widget.stage == LoadingStage.writing
        ? theme.colorScheme.primary
        : (isDark ? AppColors.darkTeal : AppColors.lightTeal);
    final title = _title;
    final subtitle = _subtitle;

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xl,
        vertical: AppSpacing.xxl,
      ),
      child: AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          // 1.0 (rest) whenever ambient motion is suppressed — see
          // _syncPulse; the controller simply never ticks then.
          final pulseScale = _pulseAnimation.value;

          return Semantics(
            label: '$title $subtitle',
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: pulseScale,
                  child: KickoffLoadingIndicator(
                    size: 80,
                    backgroundColor: theme.colorScheme.onSurface.withValues(
                      alpha: 0.05,
                    ),
                    foregroundColor: foregroundColor,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
