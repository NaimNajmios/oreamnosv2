import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/ui/core/dialogs/rate_limit_dialog.dart';
import 'package:oreamnos/ui/core/widgets/app_snackbar.dart';
import 'package:oreamnos/config/theme/app_motion.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/config/theme/app_typography.dart';
import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/core/utils/shared_content_parser.dart';
import 'package:oreamnos/core/utils/url_detector.dart';
import 'package:oreamnos/data/services/web_scraper_service.dart';
import 'package:oreamnos/domain/models/card_brief.dart';
import 'package:oreamnos/domain/services/input_parser.dart';
import 'package:oreamnos/domain/models/card_template.dart';
import 'package:oreamnos/domain/models/default_pill.dart';
import 'package:oreamnos/domain/models/title_rewrite_style.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_outlined_button.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';
import 'package:oreamnos/ui/core/widgets/app_chip.dart';
import 'package:oreamnos/ui/core/widgets/app_input.dart';
import 'package:oreamnos/ui/core/widgets/curated_post_sections.dart';
import 'package:oreamnos/ui/core/widgets/error_state.dart';
import 'package:oreamnos/ui/core/widgets/input_clear_button.dart';
import 'package:oreamnos/ui/features/generate/widgets/twitter_fallback_dialog.dart';
import 'package:oreamnos/ui/core/widgets/link_preview_card.dart';
import 'package:oreamnos/ui/core/widgets/source_attribution_card.dart';
import 'package:oreamnos/ui/core/widgets/success_overlay.dart';
import 'package:oreamnos/ui/core/widgets/swipeable_output_card.dart';
import 'package:oreamnos/ui/core/widgets/enhanced_loading_card.dart';
import 'package:oreamnos/ui/core/widgets/kickoff_mark.dart';
import 'package:oreamnos/ui/features/settings/view_models/settings_view_model.dart';
import 'package:oreamnos/ui/features/settings/views/widgets/add_pill_dialog.dart';
import 'package:oreamnos/ui/core/widgets/ocr_extraction_sheet.dart';
import 'package:oreamnos/ui/features/card_generator/view_models/card_generator_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../view_models/generate_view_model.dart';
import '../view_models/generate_state.dart';
import '../widgets/generate_action_bar.dart';
import '../widgets/generate_options_sheet.dart';
import '../widgets/generate_progress.dart';
import '../widgets/refinement_dock.dart';
import '../widgets/result_actions_bar.dart';

import 'package:oreamnos/ui/features/facebook/view_models/facebook_view_model.dart';
import 'package:oreamnos/ui/features/facebook/widgets/facebook_connection_dialog.dart';

class GenerateScreen extends ConsumerStatefulWidget {
  const GenerateScreen({super.key});

  @override
  ConsumerState<GenerateScreen> createState() => _GenerateScreenState();
}

class _GenerateScreenState extends ConsumerState<GenerateScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocusNode = FocusNode();
  final _inputCardKey = GlobalKey();
  // Link detected inside mixed text+link input, switched off by the user
  // (per-URL, like the preview dismissal below).
  String? _linkDismissedFor;
  bool _showSuccessOverlay = false;
  bool _lastSuccessState = false;
  bool _rateLimitDialogOpen = false;
  String _refineErrorDismissedFor = '';

  // Link preview metadata (fetched lazily, dismissed per-URL).
  String _previewFor = '';
  String? _previewDismissedFor;
  String? _previewTitle;
  String? _previewDesc;
  String? _previewFavicon;
  Timer? _previewDebounce;

  void _maybeFetchPreview(String url, bool isGenerating) {
    if (isGenerating || url == _previewFor || url == _previewDismissedFor) {
      return;
    }
    if (!WebScraperService.isUrl(url)) return;
    _previewFor = url;
    WebScraperService.extractArticleFromUrl(url)
        .then((article) {
          if (!mounted) return;
          if (_controller.text.trim() != url) return;
          setState(() {
            _previewTitle = article.pageTitle;
            _previewDesc = article.description;
            _previewFavicon = article.faviconUrl;
          });
        })
        .catchError((_) {});
  }

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onTextChanged);
    _inputFocusNode.addListener(_onInputFocus);
    // Quick Settings tile flow (Android `GenerateTileService` parity): the
    // tile opens the app; on launch we pick up a URL sitting in the clipboard
    // into the empty input so one tap generates.
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeQsClipboard());
  }

  Future<void> _consumeQsClipboard() async {
    final uiState = ref.read(generateViewModelProvider);
    if (!mounted ||
        _controller.text.trim().isNotEmpty ||
        uiState.pendingInput != null ||
        uiState.status != GenerateState.idle) {
      return;
    }
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty || !WebScraperService.isUrl(text)) return;
      if (!mounted || _controller.text.trim().isNotEmpty) return;
      setState(() => _controller.text = WebScraperService.normalizeUrl(text));
    } catch (_) {}
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    _inputFocusNode.removeListener(_onInputFocus);
    _inputFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final text = _controller.text.trim();
    if (text != _previewFor) {
      _previewTitle = null;
      _previewDesc = null;
      _previewFavicon = null;
    }
    _previewDebounce?.cancel();
    if (text.isNotEmpty && text != _previewDismissedFor) {
      _previewDebounce = Timer(const Duration(milliseconds: 400), () {
        if (!mounted) return;
        _maybeFetchPreview(
          text,
          ref.read(generateViewModelProvider).isGenerating,
        );
      });
    }
    setState(() {});
  }

  /// When the input gains focus, bring the source card clear of the
  /// keyboard instead of leaving the focused field hidden behind it.
  void _onInputFocus() {
    if (!_inputFocusNode.hasFocus) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final inputContext = _inputCardKey.currentContext;
      if (inputContext == null) return;
      Scrollable.ensureVisible(
        inputContext,
        duration: AppMotion.transitionSpec,
        curve: Curves.easeOutCubic,
        alignment: 0.0,
      );
    });
  }

  /// A no-link parse for the current input when its detected link was
  /// switched off via the chip; null (parse normally) otherwise.
  ParsedSharedContent? _ignoredLinkPreparsed(String raw) {
    final parsedInput = InputParser.parse(raw);
    if (parsedInput.link == null || parsedInput.link != _linkDismissedFor) {
      return null;
    }
    final trimmed = raw.trim();
    return ParsedSharedContent(
      urlType: UrlType.notUrl,
      accompanyingText: trimmed,
      originalInput: trimmed,
    );
  }

  /// Every user-triggered generation from this screen goes through here so
  /// a dismissed link stays dismissed.
  void _generateFromInput() {
    FocusScope.of(context).unfocus();
    ref
        .read(generateViewModelProvider.notifier)
        .generatePost(
          _controller.text,
          preparsed: _ignoredLinkPreparsed(_controller.text),
        );
  }

  Future<void> _checkAndShowSuccessOverlay() async {
    final prefs = await SharedPreferences.getInstance();
    final shown = prefs.getBool('hasShownSuccessOverlay') ?? false;
    if (!shown && mounted) {
      await prefs.setBool('hasShownSuccessOverlay', true);
      setState(() => _showSuccessOverlay = true);
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null && data!.text!.isNotEmpty) {
      _controller.text = data.text!;
      Haptics.lightImpact();
      setState(() {});
    }
  }

  /// Confirms discarding the current post + refinement history.
  Future<bool> _confirmDiscardPost(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start a new entry?'),
        content: const Text(
          'This discards the current post and its refinement history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _handleClear() {
    final prevText = _controller.text;
    _controller.clear();
    setState(() {});
    if (mounted) {
      AppSnackBar.show(
        context,
        'Input text cleared',
        actionLabel: 'UNDO',
        onAction: () => setState(() => _controller.text = prevText),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ref.listen<GenerateUiState>(generateViewModelProvider, (prev, next) {
      if (next.status == GenerateState.rateLimited &&
          next.suggestedFallbackProvider != null &&
          prev?.status != GenerateState.rateLimited &&
          !_rateLimitDialogOpen) {
        _rateLimitDialogOpen = true;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!context.mounted) {
            _rateLimitDialogOpen = false;
            return;
          }
          final notifier = ref.read(generateViewModelProvider.notifier);
          final settingsNotifier = ref.read(settingsViewModelProvider.notifier);
          final fallback = next.suggestedFallbackProvider!;
          final fallbackKey = await settingsNotifier.getApiKeyForProvider(
            fallback,
          );
          if (!context.mounted) {
            _rateLimitDialogOpen = false;
            return;
          }
          RateLimitDialog.show(
            context,
            suggestedFallbackProvider: fallback,
            currentProviderName: notifier.providerDisplayName,
            onRetryWithFallback: () => notifier.retryWithProvider(fallback),
            waitTimeMessage: next.rateLimitWaitMessage,
            fallbackHasKey: (fallbackKey ?? '').isNotEmpty,
          ).then((_) {
            _rateLimitDialogOpen = false;
          });
        });
      } else if (next.status != GenerateState.rateLimited &&
          _rateLimitDialogOpen &&
          prev?.status == GenerateState.rateLimited) {
        _rateLimitDialogOpen = false;
      } else if (next.status == GenerateState.error &&
          next.twitterExtractionUrl != null &&
          prev?.status != GenerateState.error) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          showDialog<String>(
            context: context,
            barrierDismissible: false,
            builder: (context) =>
                TwitterFallbackDialog(originalUrl: next.twitterExtractionUrl!),
          ).then((pastedText) {
            if (pastedText != null && pastedText.isNotEmpty) {
              _controller.text = pastedText;
              final notifier = ref.read(generateViewModelProvider.notifier);
              notifier.setPendingInput(pastedText);
              notifier.generatePost(pastedText);
            }
          });
        });
      }
    });

    // Stage changes swap a whole page of content. Move the viewport with it so
    // the user lands on the start of the result (or back at the compose form)
    // instead of in the middle of the previous stage.
    ref.listen<GenerateUiState>(generateViewModelProvider, (prev, next) {
      if (prev == null || prev.stage == next.stage) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        if (next.stage == GenerateUiStage.result) {
          _scrollController.animateTo(
            0,
            duration: AppMotion.transitionSpec,
            curve: Curves.easeOutCubic,
          );
        } else {
          _scrollController.jumpTo(0);
        }
      });
    });

    final uiState = ref.watch(generateViewModelProvider);
    final notifier = ref.read(generateViewModelProvider.notifier);
    final fbConnected = ref.watch(facebookViewModelProvider).isConnected;

    if (uiState.pendingInput != null &&
        uiState.pendingInput != _controller.text) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller.text = uiState.pendingInput!;
        _controller.selection = TextSelection.fromPosition(
          TextPosition(offset: _controller.text.length),
        );
        notifier.clearPendingInput();
      });
    }

    final hasContent = _controller.text.trim().isNotEmpty;
    final isGenerating = uiState.isGenerating;
    final hasPost = uiState.curatedPost != null;
    final stage = uiState.stage;

    if (hasPost && !_lastSuccessState) {
      _lastSuccessState = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // A share that lands on a cold start should not be interrupted by a
        // celebration the user did not trigger.
        if (!uiState.isFromShare) _checkAndShowSuccessOverlay();
      });
    } else if (!hasPost) {
      _lastSuccessState = false;
    }

    final validationMsg = uiState.validationMessage ?? uiState.errorMessage;
    final needsConfig =
        validationMsg != null &&
        (validationMsg.toLowerCase().contains('api key') ||
            validationMsg.toLowerCase().contains('model'));
    final isConfigError = uiState.status == GenerateState.error && needsConfig;
    final showTerminal =
        !hasPost &&
        (isGenerating ||
            uiState.status == GenerateState.rateLimited ||
            (uiState.status == GenerateState.error && !needsConfig));
    final busyLabel = loadingTitleFor(uiState);
    final copyText =
        uiState.curatedPost?.toPlainTextFiltered(
          showTitle: uiState.showTitle,
          uppercaseTitle: uiState.uppercaseTitle,
          showHashtags: uiState.showHashtags,
          showSource: uiState.showSource,
          appendSourceForCopy: true,
        ) ??
        '';

    return Scaffold(
      appBar: AppBar(
        leading: const Padding(
          padding: EdgeInsets.only(left: 12),
          child: Center(child: KickoffAppBarMark(size: 28)),
        ),
        title: Text(
          'Oreamnos',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.bar_chart_rounded),
            tooltip: 'Usage & Analytics',
            onPressed: () {
              Haptics.lightImpact();
              context.go(RoutePaths.usage);
            },
          ),
          const SizedBox(width: AppSpacing.xs),
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.maxContentWidth,
                      ),
                      child: SingleChildScrollView(
                        controller: _scrollController,
                        // No viewInsets padding here: the tab Scaffold
                        // already resizes its body above the keyboard
                        // (the shell Scaffold must not — see
                        // ModernAppShell), and focus scroll-into-view
                        // (_onInputFocus) brings the field clear.
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.screenHorizontal,
                          vertical: AppSpacing.base,
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          switchInCurve: Curves.easeOutCubic,
                          switchOutCurve: Curves.easeInCubic,
                          child: Column(
                            key: ValueKey(stage),
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: stage == GenerateUiStage.compose
                                ? _composeChildren(
                                    context,
                                    theme,
                                    uiState,
                                    hasContent,
                                    isGenerating,
                                    isConfigError,
                                    showTerminal,
                                    validationMsg,
                                    busyLabel,
                                  )
                                : _resultChildren(
                                    context,
                                    theme,
                                    uiState,
                                    copyText,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _buildActionBar(context, hasPost && !isGenerating, fbConnected),
              ],
            ),
          ),
          if (_showSuccessOverlay)
            SuccessOverlay(
              onDismiss: () {
                if (mounted) setState(() => _showSuccessOverlay = false);
              },
            ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Compose stage
  // ---------------------------------------------------------------------------

  List<Widget> _composeChildren(
    BuildContext context,
    ThemeData theme,
    GenerateUiState uiState,
    bool hasContent,
    bool isGenerating,
    bool isConfigError,
    bool showTerminal,
    String? validationMsg,
    String busyLabel,
  ) {
    final children = <Widget>[];

    if (isConfigError && validationMsg != null) {
      children.add(_validationBanner(theme, validationMsg));
      children.add(const SizedBox(height: AppSpacing.base));
    }

    if (showTerminal) {
      children.add(_sourceSummary(theme, busyLabel));
      children.add(const SizedBox(height: AppSpacing.md));
      children.add(_progressOrErrorPanel(context, theme, uiState));
      children.add(const SizedBox(height: AppSpacing.base));
      children.add(_composeAction(context, uiState, hasContent));
      return children;
    }

    if (!hasContent && uiState.recentInputs.isEmpty) {
      children.add(_hero(theme));
    }

    children.add(
      _sourceCard(
        context,
        uiState,
        WebScraperService.isUrl(_controller.text.trim()),
        hasContent,
        isGenerating,
      ),
    );

    if (uiState.pendingCardData != null && !isGenerating) {
      children.add(const SizedBox(height: AppSpacing.md));
      children.add(_buildOcrDraftCard(context, theme, uiState));
    }

    if (uiState.recentInputs.isNotEmpty && !isGenerating) {
      children.add(const SizedBox(height: AppSpacing.md));
      children.add(_recentInputs(theme, uiState));
    }

    children.add(const SizedBox(height: AppSpacing.md));
    children.add(_optionsTile(context, theme, uiState, isGenerating));
    children.add(const SizedBox(height: AppSpacing.base));
    children.add(_composeAction(context, uiState, hasContent));
    return children;
  }

  /// The single primary action for the Compose stage, placed in the scroll
  /// body directly under "AI & options" instead of floating above the nav bar.
  Widget _composeAction(
    BuildContext context,
    GenerateUiState uiState,
    bool hasContent,
  ) {
    final notifier = ref.read(generateViewModelProvider.notifier);

    if (uiState.isGenerating) {
      return AppOutlinedButton(
        label: 'Stop',
        icon: Icons.stop_circle,
        onPressed: notifier.cancelGeneration,
      );
    }

    if (uiState.status == GenerateState.error ||
        uiState.status == GenerateState.rateLimited) {
      return AppButton(
        label: 'Retry generation',
        icon: Icons.refresh_rounded,
        onPressed: () {
          if (uiState.status == GenerateState.rateLimited &&
              uiState.suggestedFallbackProvider != null) {
            notifier.retryWithProvider(uiState.suggestedFallbackProvider!);
          } else {
            _generateFromInput();
          }
        },
      );
    }

    return AppButton(
      label: 'Generate Post',
      icon: Icons.auto_awesome_rounded,
      onPressed: hasContent ? _generateFromInput : null,
    );
  }

  Widget _hero(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.base,
        bottom: AppSpacing.xl,
      ),
      child: Column(
        children: [
          SvgPicture.asset(
            'icon/icon_kickoff_transparent.svg',
            width: 64,
            height: 64,
            colorFilter: ColorFilter.mode(
              theme.colorScheme.primary,
              BlendMode.srcIn,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Turn match reports into ready-to-post captions',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
        ],
      ),
    );
  }

  Widget _validationBanner(ThemeData theme, String message) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      backgroundColor: theme.colorScheme.errorContainer.withValues(alpha: 0.6),
      borderColor: theme.colorScheme.error.withValues(alpha: 0.2),
      borderRadius: AppSpacing.borderRadiusLg,
      boxShadow: const [],
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Haptics.lightImpact();
              GenerateOptionsSheet.show(context, isGenerating: false);
            },
            child: const Text('Configure'),
          ),
        ],
      ),
    );
  }

  Widget _sourceSummary(ThemeData theme, String busyLabel) {
    final text = _controller.text.trim();
    final detectedLink = InputParser.findLink(text);
    final label = detectedLink != null
        ? (Uri.tryParse(detectedLink)?.host ?? 'Article link')
        : (text.length > 52 ? '${text.substring(0, 52)}…' : text);
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Semantics(
        label: 'Source: $label. $busyLabel',
        child: Row(
          children: [
            Icon(
              Icons.description_outlined,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label.isEmpty ? 'Pasted source' : label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              '${_controller.text.length} chars',
              style: AppTypography.mono(
                fontSize: 11,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _progressOrErrorPanel(
    BuildContext context,
    ThemeData theme,
    GenerateUiState uiState,
  ) {
    if (uiState.status == GenerateState.error) {
      return ErrorState(
        message: uiState.errorMessage ?? 'An unexpected error occurred.',
      );
    }
    if (uiState.status == GenerateState.rateLimited) {
      return ErrorState(
        title: 'Rate Limit Reached',
        message: uiState.errorMessage ?? 'Provider quota limit reached.',
        icon: Icons.hourglass_empty_rounded,
      );
    }
    return EnhancedLoadingCard(
      stage: loadingStageFor(uiState),
      notice: uiState.fallbackNotice,
    );
  }

  Widget _sourceCard(
    BuildContext context,
    GenerateUiState viewModel,
    bool isUrl,
    bool hasContent,
    bool isGenerating,
  ) {
    final theme = Theme.of(context);
    final charCount = _controller.text.length;
    final wordCount = _controller.text.trim().isEmpty
        ? 0
        : _controller.text.trim().split(RegExp(r'\s+')).length;
    // A link embedded in your own text: shown as a chip so it can be
    // switched off (generation then uses the text alone).
    final parsedInput = InputParser.parse(_controller.text);
    final detectedLink =
        parsedInput.hasTextWithLink && parsedInput.link != _linkDismissedFor
        ? parsedInput.link
        : null;

    return AppCard(
      key: _inputCardKey,
      padding: const EdgeInsets.all(AppSpacing.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppInput(
            controller: _controller,
            focusNode: _inputFocusNode,
            hint: 'Paste football news or article URL...',
            minLines: 3,
            maxLines: 6,
            maxLength: AppConstants.maxInputChars,
          ),
          if (detectedLink != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.link_rounded,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    detectedLink,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Ignore link',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: isGenerating
                      ? null
                      : () {
                          Haptics.lightImpact();
                          setState(() => _linkDismissedFor = detectedLink);
                        },
                ),
              ],
            ),
          ],
          if (viewModel.linkedContentStatus == LinkedContentStatus.failed) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  Icons.link_off_rounded,
                  size: 16,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Couldn’t read the linked page — your text will be used alone',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (viewModel.isExtractingImage) ...[
            const SizedBox(height: AppSpacing.sm),
            const EnhancedLoadingCard(stage: LoadingStage.scanning),
          ],
          if (isUrl && _controller.text.trim() != _previewDismissedFor) ...[
            const SizedBox(height: AppSpacing.sm),
            LinkPreviewCard(
              url: _controller.text.trim(),
              title: _previewTitle,
              description: _previewDesc,
              faviconUrl: _previewFavicon,
              isLoading: isGenerating,
              onDismiss: () => setState(() {
                _previewDismissedFor = _controller.text.trim();
                _previewTitle = null;
                _previewDesc = null;
                _previewFavicon = null;
              }),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (hasContent)
                      InputClearButton(onClear: _handleClear)
                    else
                      AppChip(
                        label: 'Paste',
                        icon: Icons.content_paste_rounded,
                        onTap: isGenerating ? null : _pasteFromClipboard,
                        selected: false,
                      ),
                    AppChip(
                      label: viewModel.isExtractingImage
                          ? 'Scanning…'
                          : 'Scan image',
                      icon: Icons.document_scanner_outlined,
                      onTap: isGenerating || viewModel.isExtractingImage
                          ? null
                          : () {
                              final settings = ref.read(
                                settingsViewModelProvider,
                              );
                              OcrExtractionSheet.show(
                                context,
                                visionMode: settings.visionMode,
                                onModeChanged: (m) => ref
                                    .read(settingsViewModelProvider.notifier)
                                    .setVisionMode(m),
                                onSourceSelected: (source) => ref
                                    .read(generateViewModelProvider.notifier)
                                    .extractTextFromImage(source),
                              );
                            },
                      selected: false,
                    ),
                  ],
                ),
              ),
              if (hasContent) ...[
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: charCount > AppConstants.maxInputChars
                          ? theme.colorScheme.error.withValues(alpha: 0.08)
                          : Colors.transparent,
                      borderRadius: AppSpacing.borderRadiusPill,
                    ),
                    child: Text(
                      '$wordCount words • $charCount chars',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.mono(
                        fontSize: 11,
                        fontWeight: charCount > AppConstants.maxInputChars
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: charCount > AppConstants.maxInputChars
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurface.withValues(
                                alpha: 0.55,
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _recentInputs(ThemeData theme, GenerateUiState uiState) {
    return Row(
      children: [
        Text(
          'Recent:',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: uiState.recentInputs.take(5).map((r) {
                final truncated = r.length > 24 ? '${r.substring(0, 24)}…' : r;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: AppChip(
                    label: truncated,
                    onTap: () {
                      _controller.text = r;
                      setState(() {});
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _optionsTile(
    BuildContext context,
    ThemeData theme,
    GenerateUiState uiState,
    bool isGenerating,
  ) {
    final selected = ref.watch(
      settingsViewModelProvider.select(
        (s) => (
          provider: s.selectedProvider,
          model: s.selectedModel,
          tone: s.toneMode,
        ),
      ),
    );
    final modelLabel = (selected.model?.isNotEmpty ?? false)
        ? selected.model!
        : selected.provider.defaultModelId;
    final tone = selected.tone.isEmpty
        ? 'Balanced'
        : selected.tone[0].toUpperCase() + selected.tone.substring(1);
    final summary = '${selected.provider.displayName} • $modelLabel • $tone';

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: InkWell(
        onTap: isGenerating
            ? null
            : () {
                Haptics.lightImpact();
                GenerateOptionsSheet.show(context, isGenerating: isGenerating);
              },
        borderRadius: AppSpacing.borderRadiusLg,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Row(
            children: [
              Icon(
                Icons.auto_awesome_outlined,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Result stage
  // ---------------------------------------------------------------------------

  List<Widget> _resultChildren(
    BuildContext context,
    ThemeData theme,
    GenerateUiState uiState,
    String copyText,
  ) {
    final post = uiState.curatedPost!;
    final notifier = ref.read(generateViewModelProvider.notifier);
    final children = <Widget>[
      ResultActionsBar(
        isEditing: uiState.isEditMode,
        onToggleEdit: notifier.toggleEditMode,
        onCardStudio: () {
          final settingsState = ref.read(settingsViewModelProvider);
          final cardModelId = (settingsState.selectedModel?.isNotEmpty ?? false)
              ? settingsState.selectedModel!
              : settingsState.selectedProvider.defaultModelId;
          final brief = CardBrief.fromPost(
            title: post.title,
            bodyMarkdown: post.bodyMarkdown,
            provider: settingsState.selectedProvider,
            modelId: cardModelId,
          );
          context.push(RoutePaths.cardGenerator, extra: brief);
        },
        onReadingMode: () {
          context.push(
            RoutePaths.readingMode,
            extra: {
              'curatedPost': post,
              'copyText': copyText,
              'uppercaseTitle': uiState.uppercaseTitle,
            },
          );
        },
        copyText: copyText,
      ),
    ];

    final errorMessage = uiState.errorMessage;
    if ((uiState.status == GenerateState.error ||
            uiState.status == GenerateState.rateLimited) &&
        errorMessage != null &&
        _refineErrorDismissedFor != errorMessage) {
      children.add(const SizedBox(height: AppSpacing.sm));
      children.add(
        _refineErrorBanner(theme, errorMessage, () {
          setState(() => _refineErrorDismissedFor = errorMessage);
        }),
      );
    }

    // A refinement is still a generation: keep a reachable Stop in the body
    // instead of floating a bar above the navigation bar.
    if (uiState.isGenerating) {
      children.add(const SizedBox(height: AppSpacing.sm));
      children.add(
        AppOutlinedButton(
          label: 'Stop',
          icon: Icons.stop_circle,
          onPressed: notifier.cancelGeneration,
        ),
      );
    }

    children.addAll([
      const SizedBox(height: AppSpacing.md),
      Text(
        'Included in copy',
        style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            AppChip(
              label: 'Title',
              icon: uiState.showTitle ? Icons.check_rounded : null,
              selected: uiState.showTitle,
              onTap: notifier.toggleTitle,
            ),
            const SizedBox(width: AppSpacing.sm),
            AppChip(
              label: 'Uppercase',
              icon: uiState.uppercaseTitle ? Icons.check_rounded : null,
              selected: uiState.showTitle && uiState.uppercaseTitle,
              onTap: uiState.showTitle ? notifier.toggleUppercaseTitle : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            AppChip(
              label: 'Hashtags',
              icon: uiState.showHashtags ? Icons.check_rounded : null,
              selected: uiState.showHashtags,
              onTap: notifier.toggleHashtags,
            ),
            const SizedBox(width: AppSpacing.sm),
            AppChip(
              label: 'Source',
              icon: uiState.showSource ? Icons.check_rounded : null,
              selected: uiState.showSource,
              onTap: notifier.toggleSource,
            ),
          ],
        ),
      ),
      if (uiState.linkedContentStatus != LinkedContentStatus.none) ...[
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Icon(
              uiState.linkedContentStatus == LinkedContentStatus.appended
                  ? Icons.link_rounded
                  : Icons.link_off_rounded,
              size: 14,
              color: uiState.linkedContentStatus == LinkedContentStatus.appended
                  ? theme.colorScheme.primary
                  : theme.colorScheme.error,
            ),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                uiState.linkedContentStatus == LinkedContentStatus.appended
                    ? 'Linked content appended (${Uri.tryParse(uiState.linkedUrl)?.host ?? uiState.linkedUrl})'
                    : 'Couldn’t read the linked page — generated from your text only',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      SwipeableOutputCard(
        content: copyText,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (uiState.pendingCardData != null) ...[
              AppOutlinedButton(
                label: 'Review scanned stats',
                icon: Icons.tune_rounded,
                onPressed: () => _reviewOcrDraft(uiState),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (uiState.isGenerating) ...[
              LinearProgressIndicator(
                backgroundColor: theme.colorScheme.primary.withValues(
                  alpha: 0.1,
                ),
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            if (uiState.isEditMode)
              _PostEditor(
                key: ValueKey(post.rawMarkdown),
                title: post.title,
                body: post.bodyMarkdown,
                onSave: (title, body) =>
                    notifier.saveEditedPost(title: title, body: body),
                onCancel: notifier.toggleEditMode,
              )
            else ...[
              TitleBlock(
                title: post.title,
                visible: uiState.showTitle,
                uppercase: uiState.uppercaseTitle,
              ),
              if (uiState.showTitle) ...[
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: uiState.isGenerating
                          ? null
                          : () => _showTitleEditor(context, uiState),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit title'),
                    ),
                    TextButton.icon(
                      onPressed:
                          uiState.isGenerating ||
                              post.bodyMarkdown.trim().isEmpty
                          ? null
                          : () => _showTitleEditor(context, uiState),
                      icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                      label: const Text('Rewrite title'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
              ],
              BodyBlock(bodyMarkdown: post.bodyMarkdown),
            ],
            if (uiState.showHashtags && post.hashtags.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.base),
              HashtagChips(hashtags: post.hashtags, visible: true),
            ],
            if (uiState.showSource && !post.source.isEmpty) ...[
              const SizedBox(height: AppSpacing.base),
              SourceAttributionCard(source: post.source),
            ],
            if (uiState.isResearchModeEnabled &&
                (uiState.researchSources.isNotEmpty ||
                    uiState.searchSources.isNotEmpty)) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Web research',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                  if ((uiState.researchDigest ?? '').isNotEmpty)
                    TextButton(
                      onPressed: () => _showResearchContext(context, uiState),
                      child: const Text('View context'),
                    ),
                ],
              ),
              Text(
                'Context lookup only — not the post’s own source '
                '(shown separately under “Sumber”).',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: uiState.researchSources.isNotEmpty
                    ? uiState.researchSources.map((source) {
                        final label = source.outlet.trim().isNotEmpty
                            ? source.outlet.trim()
                            : (source.title.trim().isNotEmpty
                                  ? source.title.trim()
                                  : source.domain);
                        return _researchChip(
                          theme,
                          label: label,
                          tooltip: '${source.title}\n${source.url}',
                        );
                      }).toList()
                    : uiState.searchSources.map((url) {
                        final domain = Uri.tryParse(url)?.host ?? url;
                        return _researchChip(
                          theme,
                          label: domain,
                          tooltip: url,
                        );
                      }).toList(),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      RefinementDock(
        customPills: ref.watch(
          settingsViewModelProvider.select((s) => s.customPills),
        ),
        selectedIds: uiState.selectedPillIds,
        isGenerating: uiState.isGenerating,
        canUndo: uiState.canUndo,
        applyCount: uiState.selectedPillIds.length,
        onTogglePill: notifier.togglePillSelection,
        onAddCustomPill: () => AddPillDialog.show(context),
        onEditCustomPill: (pill) =>
            AddPillDialog.show(context, existingPill: pill),
        onUndo: () {
          notifier.undoLastRefinement();
          AppSnackBar.showUndone(context, 'Undid last refinement');
        },
        onRegenerateFromSource: () {
          // A plain Regenerate starts over from the source, so stale pill
          // selections from the previous result must not carry over.
          notifier.clearPillSelection();
          _generateFromInput();
        },
        onApply: () {
          final customPills = ref.read(settingsViewModelProvider).customPills;
          final pillInstructionMap = {
            for (final p in kDefaultRefinementPills) p.id: p.instruction,
            for (final p in customPills) p.id: p.instruction,
          };
          notifier.refineSelectedPills(pillInstructionMap);
        },
      ),
      const SizedBox(height: AppSpacing.base),
    ]);
    return children;
  }

  Widget _refineErrorBanner(
    ThemeData theme,
    String message,
    VoidCallback onDismiss,
  ) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      backgroundColor: theme.colorScheme.errorContainer.withValues(alpha: 0.6),
      borderColor: theme.colorScheme.error.withValues(alpha: 0.2),
      borderRadius: AppSpacing.borderRadiusLg,
      boxShadow: const [],
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            size: 18,
            color: theme.colorScheme.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onErrorContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, size: 18),
            tooltip: 'Dismiss',
            onPressed: onDismiss,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Sticky footer
  // ---------------------------------------------------------------------------

  Widget _buildActionBar(BuildContext context, bool hasPost, bool fbConnected) {
    // Compose actions (Generate / Retry / Stop) live in the scroll body under
    // "AI & options". Only the Result stage keeps a pinned footer.
    if (!hasPost) return const SizedBox.shrink();

    final notifier = ref.read(generateViewModelProvider.notifier);
    return GenerateActionBar(
      publishLabel: fbConnected ? 'Review & publish' : 'Connect a Page',
      onPublish: () {
        Haptics.lightImpact();
        if (!fbConnected) {
          FacebookConnectionDialog.show(context);
          return;
        }
        context.go(RoutePaths.publish);
      },
      onNewEntry: () async {
        final discard = await _confirmDiscardPost(context);
        if (!discard || !context.mounted) return;
        _handleClear();
        notifier.reset();
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------------

  Widget _researchChip(
    ThemeData theme, {
    required String label,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: theme.colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: AppSpacing.borderRadiusPill,
          border: Border.all(
            color: theme.colorScheme.primary.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.link_rounded,
              size: 12,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 4),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Title-only editor: manual typing (unrestricted) plus AI rewrites in
  /// Faithful / More engaging / Clickbait / Question styles. AI styles are
  /// grounded only in the generated title + body (see
  /// `GenerateViewModel.rewriteTitle`) and never touch the body; both paths
  /// push undo history.
  Future<void> _showTitleEditor(
    BuildContext context,
    GenerateUiState viewModel,
  ) async {
    final theme = Theme.of(context);
    final post = viewModel.curatedPost;
    if (post == null) return;
    final controller = TextEditingController(text: post.title);
    final canRewrite =
        post.bodyMarkdown.trim().isNotEmpty && !viewModel.isGenerating;
    final notifier = ref.read(generateViewModelProvider.notifier);

    IconData iconFor(TitleRewriteStyle style) => switch (style) {
      TitleRewriteStyle.faithful => Icons.refresh_rounded,
      TitleRewriteStyle.engaging => Icons.local_fire_department_outlined,
      TitleRewriteStyle.clickbait => Icons.bolt_rounded,
      TitleRewriteStyle.question => Icons.help_outline_rounded,
    };

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.sm,
            AppSpacing.base,
            AppSpacing.base + MediaQuery.viewInsetsOf(sheetContext).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Title',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(sheetContext).pop(),
                  ),
                ],
              ),
              AppInput(
                controller: controller,
                hint: 'Post headline',
                maxLines: 2,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'AI rewrites use only the generated post text under the '
                'title — never the original source.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.base),
              Text(
                'Rewrite with AI',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final style in TitleRewriteStyle.values)
                    AppChip(
                      label: style.label,
                      icon: iconFor(style),
                      selected: false,
                      onTap: canRewrite
                          ? () async {
                              Navigator.of(sheetContext).pop();
                              await notifier.rewriteTitle(style);
                              if (!mounted || !context.mounted) return;
                              final next = ref.read(generateViewModelProvider);
                              if (next.status == GenerateState.success) {
                                AppSnackBar.show(
                                  context,
                                  'Title updated',
                                  actionLabel: 'UNDO',
                                  onAction: () => ref
                                      .read(generateViewModelProvider.notifier)
                                      .undoLastRefinement(),
                                );
                              }
                            }
                          : null,
                    ),
                ],
              ),
              if (!canRewrite) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'AI rewrites need generated body text — manual editing '
                  'still works.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.base),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(sheetContext).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  AppButton(
                    label: 'Save',
                    height: 44,
                    onPressed: () {
                      final title = controller.text.trim();
                      if (title.isEmpty) return;
                      Navigator.of(sheetContext).pop();
                      notifier.saveEditedPost(title: title);
                      AppSnackBar.show(
                        context,
                        'Title saved',
                        actionLabel: 'UNDO',
                        onAction: () => ref
                            .read(generateViewModelProvider.notifier)
                            .undoLastRefinement(),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
  }

  void _showResearchContext(BuildContext context, GenerateUiState viewModel) {
    final theme = Theme.of(context);
    final queryController = TextEditingController(
      text: viewModel.researchQuery ?? '',
    );
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Research context'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Query (editable — fix it and re-run):',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              TextField(
                controller: queryController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'e.g. Max Dowman Arsenal contract',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Digest used by the model:',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                (viewModel.researchDigest ?? '').trim().isEmpty
                    ? 'No digest recorded.'
                    : viewModel.researchDigest!,
              ),
              if (viewModel.researchSources.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Sources checked:',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                for (final source in viewModel.researchSources)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      '${source.displayLabel} · ${source.title}',
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: const Text('Re-run'),
            onPressed: () {
              final query = queryController.text.trim();
              if (query.isEmpty) return;
              Navigator.of(dialogContext).pop();
              ref.read(generateViewModelProvider.notifier).rerunResearch(query);
            },
          ),
        ],
      ),
    ).whenComplete(queryController.dispose);
  }

  /// Seeds Card Studio from a local-OCR draft and opens the review sheet.
  void _reviewOcrDraft(GenerateUiState viewModel) {
    final data = viewModel.pendingCardData;
    if (data == null) return;
    final json = data.toJson();
    final home = '${json['homeTeam'] ?? json['teamName'] ?? ''}'.trim();
    final away = '${json['awayTeam'] ?? json['competition'] ?? ''}'.trim();
    final title = home.isNotEmpty
        ? (away.isNotEmpty ? '$home vs $away' : home)
        : 'Match stats scanned';
    final settings = ref.read(settingsViewModelProvider);

    ref
        .read(cardGeneratorViewModelProvider.notifier)
        .seedFromOcr(
          cardData: data,
          template:
              viewModel.pendingTemplate ?? CardTemplate.matchStatsComparison,
          brief: CardBrief(
            headline: title,
            subtext: away,
            provider: settings.selectedProvider,
            modelId:
                settings.selectedModel ??
                settings.selectedProvider.defaultModelId,
          ),
          lowConfidenceKeys: viewModel.pendingOcrLowConfidenceKeys,
          notice: viewModel.pendingOcrNotice,
        );
    context.push(RoutePaths.cardGenerator);
  }

  /// Handoff card for the explicit local-OCR path. Numbers here are drafts:
  /// the user must review them in Studio Deck before export or publishing.
  Widget _buildOcrDraftCard(
    BuildContext context,
    ThemeData theme,
    GenerateUiState viewModel,
  ) {
    final data = viewModel.pendingCardData!;
    final json = data.toJson();
    final home = '${json['homeTeam'] ?? json['teamName'] ?? ''}'.trim();
    final away = '${json['awayTeam'] ?? json['competition'] ?? ''}'.trim();
    final title = home.isNotEmpty
        ? (away.isNotEmpty ? '$home vs $away' : home)
        : 'Match stats scanned';

    return AppCard(
      key: const ValueKey('ocrDraft'),
      padding: const EdgeInsets.all(AppSpacing.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.document_scanner_outlined,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Scanned on your device. Review every value in Studio Deck '
            'before exporting or publishing.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppOutlinedButton(
            label: 'Review in Studio Deck',
            icon: Icons.tune_rounded,
            onPressed: () => _reviewOcrDraft(viewModel),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () =>
                  ref.read(generateViewModelProvider.notifier).reset(),
              child: const Text('Discard scan'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Inline title/body editor shown when output edit mode is on.
class _PostEditor extends StatefulWidget {
  const _PostEditor({
    super.key,
    required this.title,
    required this.body,
    required this.onSave,
    required this.onCancel,
  });

  final String title;
  final String body;
  final void Function(String title, String body) onSave;
  final VoidCallback onCancel;

  @override
  State<_PostEditor> createState() => _PostEditorState();
}

class _PostEditorState extends State<_PostEditor> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _bodyCtrl;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.title);
    _bodyCtrl = TextEditingController(text: widget.body);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppInput(
          controller: _titleCtrl,
          label: 'Title',
          hint: 'Post headline',
          maxLines: 2,
        ),
        const SizedBox(height: AppSpacing.md),
        AppInput(
          controller: _bodyCtrl,
          label: 'Body',
          hint: 'Post body',
          minLines: 6,
          maxLines: 12,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(onPressed: widget.onCancel, child: const Text('Cancel')),
            const SizedBox(width: AppSpacing.sm),
            AppButton(
              label: 'Save',
              height: 44,
              onPressed: () =>
                  widget.onSave(_titleCtrl.text.trim(), _bodyCtrl.text.trim()),
            ),
          ],
        ),
      ],
    );
  }
}
