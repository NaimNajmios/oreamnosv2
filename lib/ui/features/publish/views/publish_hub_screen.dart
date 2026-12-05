import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:oreamnos/config/routes/app_router.dart';
import 'package:oreamnos/config/theme/app_spacing.dart';
import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/facebook_draft_store.dart';
import 'package:oreamnos/data/services/facebook_insights_refresher.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/data/services/facebook_export_service.dart';
import 'package:oreamnos/data/services/facebook_workflow_store.dart';
import 'package:oreamnos/data/services/facebook_history_service.dart';
import 'package:oreamnos/data/services/log_service.dart';
import 'package:oreamnos/domain/models/facebook_page_insights.dart';
import 'package:oreamnos/domain/models/facebook_post_record.dart';
import 'package:oreamnos/domain/models/posting_time_slot.dart';
import 'package:oreamnos/domain/services/best_time_to_post.dart';
import 'package:oreamnos/ui/core/utils/haptics.dart';
import 'package:oreamnos/ui/core/widgets/app_button.dart';
import 'package:oreamnos/ui/core/widgets/app_card.dart';
import 'package:oreamnos/ui/features/facebook/view_models/facebook_state.dart';
import 'package:oreamnos/ui/features/facebook/utils/facebook_external_links.dart';
import 'package:oreamnos/ui/features/facebook/view_models/facebook_view_model.dart';
import 'package:oreamnos/ui/features/facebook/widgets/compose/facebook_compose_widgets.dart';
import 'package:oreamnos/ui/features/facebook/widgets/facebook_stat_line.dart';
import 'package:oreamnos/ui/features/facebook/widgets/facebook_connection_banner.dart';
import 'package:oreamnos/ui/features/facebook/widgets/facebook_connection_dialog.dart';
import 'package:oreamnos/ui/features/facebook/widgets/facebook_storage_tile.dart';
import 'package:oreamnos/ui/features/facebook/widgets/page_switcher_sheet.dart';
import 'package:oreamnos/ui/features/publish/view_models/facebook_drafts_view_model.dart';
import 'package:oreamnos/ui/features/publish/view_models/facebook_performance_view_model.dart';
import 'package:oreamnos/ui/features/publish/view_models/publish_handoff_view_model.dart';

/// Tab-level home for publishing: Page, new post, drafts, schedule and
/// recent posts. Detail screens stay full-screen pushes.
class PublishHubScreen extends ConsumerStatefulWidget {
  const PublishHubScreen({super.key});

  @override
  ConsumerState<PublishHubScreen> createState() => _PublishHubScreenState();
}

class _PublishHubScreenState extends ConsumerState<PublishHubScreen> {
  bool _insightsBannerDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh({bool force = false}) async {
    ref.read(facebookDraftsProvider.notifier).refresh();
    if (ref.read(facebookViewModelProvider).isConnected) {
      ref
          .read(facebookViewModelProvider.notifier)
          .checkConnectionHealth(force: force);
      unawaited(
        ref
            .read(facebookInsightsRefresherProvider.notifier)
            .refreshStale(force: force)
            .then<void>((_) {}, onError: (_) {}),
      );
      await ref
          .read(facebookDraftProvider.notifier)
          .reconcileScheduled(force: force);
      await ref
          .read(facebookPerformanceProvider.notifier)
          .ensureLoaded(force: force);
    }
  }

  /// Confirms replacing a non-empty draft before the generated post takes over.
  /// Returns false when the user cancels.
  Future<bool> _confirmReplaceDraft(String nextText) async {
    final draft = ref.read(facebookDraftProvider);
    if (draft.isEmpty || draft.text.trim() == nextText.trim()) {
      return true;
    }
    final replace = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Replace current draft?'),
        content: const Text(
          'Your current draft will be saved first, then replaced with the generated post.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save & replace'),
          ),
        ],
      ),
    );
    if (replace != true) return false;
    await ref.read(facebookDraftProvider.notifier).saveDraftNow();
    return true;
  }

  Future<void> _openHandoff(
    PublishHandoff handoff, {
    bool schedule = false,
  }) async {
    if (!await _confirmReplaceDraft(handoff.text)) return;
    final draft = ref.read(facebookDraftProvider);
    final notifier = ref.read(facebookDraftProvider.notifier);
    if (draft.isEmpty || draft.text.trim() != handoff.text.trim()) {
      notifier.startDraft(handoff.text, title: handoff.title);
      if (schedule) {
        final slots = ref.read(bestTimeToPostProvider);
        notifier.setScheduledAt(
          slots.isEmpty
              ? DateTime.now().add(const Duration(hours: 1))
              : BestTimeToPost.nextOccurrence(slots.first),
        );
      }
    } else if (schedule && draft.publishMode != FacebookPublishMode.scheduled) {
      final slots = ref.read(bestTimeToPostProvider);
      notifier.setScheduledAt(
        slots.isEmpty
            ? DateTime.now().add(const Duration(hours: 1))
            : BestTimeToPost.nextOccurrence(slots.first),
      );
    }
    if (!mounted) return;
    await context.push(RoutePaths.facebookCompose);
    if (mounted) _refresh();
  }

  Future<void> _scheduleAt(DateTime at) async {
    final notifier = ref.read(facebookDraftProvider.notifier);
    final handoff = ref.read(publishHandoffProvider);
    if (handoff != null) {
      if (!await _confirmReplaceDraft(handoff.text)) return;
      notifier.startDraft(handoff.text, title: handoff.title);
    } else if (ref.read(facebookDraftProvider).isEmpty) {
      notifier.startEmptyDraft();
    }
    notifier.setScheduledAt(at);
    if (!mounted) return;
    await context.push(RoutePaths.facebookCompose);
    if (mounted) _refresh();
  }

  Future<void> _newPost() async {
    ref.read(facebookDraftProvider.notifier).startEmptyDraft();
    await context.push(RoutePaths.facebookCompose);
    if (mounted) _refresh();
  }

  Future<void> _continueDraft(FacebookDraftRecord? saved) async {
    final active = ref.read(facebookDraftProvider);
    if (active.isEmpty && saved != null) {
      final opened = await ref
          .read(facebookDraftProvider.notifier)
          .openDraft(saved.id);
      if (!opened) return;
    }
    if (!mounted) return;
    await context.push(RoutePaths.facebookCompose);
    if (mounted) _refresh();
  }

  Future<void> _openHistory({required String tab}) async {
    await context.push('${RoutePaths.facebookHistory}?tab=$tab');
    if (mounted) _refresh();
  }

  Future<void> _openDrafts() async {
    await context.push(RoutePaths.facebookDrafts);
    if (mounted) _refresh();
  }

  Future<void> _openCalendar() async {
    await context.push(RoutePaths.facebookCalendar);
    if (mounted) _refresh();
  }

  Future<void> _openWorkflows() async {
    await context.push(RoutePaths.facebookWorkflows);
    if (mounted) _refresh();
  }

  Future<void> _exportHistory() async {
    final format = await showModalBottomSheet<FacebookExportFormat>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('CSV (spreadsheet)'),
              subtitle: const Text('Opens in Excel, Numbers or Sheets'),
              onTap: () =>
                  Navigator.pop(sheetContext, FacebookExportFormat.csv),
            ),
            ListTile(
              leading: const Icon(Icons.data_object_rounded),
              title: const Text('JSON (backup)'),
              subtitle: const Text('Every local record and cached metric'),
              onTap: () =>
                  Navigator.pop(sheetContext, FacebookExportFormat.json),
            ),
          ],
        ),
      ),
    );
    if (format == null || !mounted) return;
    final records = ref.read(facebookHistoryProvider);
    if (records.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Nothing to export yet')));
      return;
    }
    final insights = ref.read(facebookPerformanceProvider).data;
    try {
      final service = getIt<FacebookExportService>();
      final file = await service.write(
        format: format,
        records: records,
        insights: insights,
      );
      await service.share(file);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Export ready')));
    } catch (e) {
      if (getIt.isRegistered<LogService>()) {
        getIt<LogService>().warning('Export failed: $e', tag: 'Facebook');
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Couldn't create the export")),
      );
    }
  }

  void _openPage() {
    final connection = ref.read(facebookViewModelProvider);
    if (connection.pages.isEmpty || !connection.isConnected) {
      FacebookConnectionDialog.show(context);
    } else {
      PageSwitcherSheet.show(context);
    }
  }

  Future<void> _openPerformance() async {
    await context.push(RoutePaths.facebookPerformance);
    if (mounted) _refresh();
  }

  Future<void> _openDiagnostics() async {
    await context.push(RoutePaths.facebookDiagnostics);
    if (mounted) _refresh();
  }

  Future<void> _retryStory(FacebookPostRecord record) async {
    final error = await ref
        .read(facebookHistoryProvider.notifier)
        .retryStory(record.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(error ?? 'Story published')));
  }

  Future<void> _retryAllStories() async {
    Haptics.lightImpact();
    final summary = await ref
        .read(facebookHistoryProvider.notifier)
        .retryFailedStories();
    if (!mounted) return;
    final message = summary.failed == 0
        ? '${summary.succeeded} '
              '${summary.succeeded == 1 ? 'Story' : 'Stories'} published'
        : '${summary.succeeded} published · ${summary.failed} failed';
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final connection = ref.watch(facebookViewModelProvider);
    final history = ref.watch(facebookHistoryProvider);
    final drafts = ref.watch(facebookDraftsProvider);
    final activeDraft = ref.watch(facebookDraftProvider);
    final handoff = ref.watch(publishHandoffProvider);
    final performance = ref.watch(facebookPerformanceProvider);
    final refresher = ref.watch(facebookInsightsRefresherProvider);
    final topPosts = ref.watch(facebookTopPostsProvider);
    final bestSlots = ref.watch(bestTimeToPostProvider);
    final bestReason = ref.watch(bestTimeToPostReasonProvider);
    final store = getIt<FacebookWorkflowStore>();
    final workflow = store.defaultForPage(connection.activePageId);

    // Reconnect/Page switch changes the token behind the cached performance
    // snapshot. Force a refresh instead of waiting for the 30-minute TTL.
    ref.listen(facebookViewModelProvider, (previous, next) {
      if (previous == null ||
          previous.connectionRevision == next.connectionRevision) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refresh(force: next.isConnected);
      });
    });

    final scheduled = history.where((r) => r.isScheduled).toList()
      ..sort(
        (a, b) => (a.scheduledAt ?? DateTime.now()).compareTo(
          b.scheduledAt ?? DateTime.now(),
        ),
      );
    final published = history.where((r) => !r.isScheduled).toList();
    final failedStories = history.where((r) => r.storyFailed).length;
    final nextScheduled = scheduled.isEmpty ? null : scheduled.first;
    final recent = published.take(3).toList();
    final continueDraft = activeDraft.isEmpty
        ? (drafts.isEmpty ? null : drafts.first)
        : null;
    final hasActiveDraft = !activeDraft.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Publish',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        actions: [
          IconButton(
            tooltip: connection.isConnected ? 'Switch Page' : 'Connect Page',
            onPressed: _openPage,
            icon: const Icon(Icons.switch_account_rounded, size: 20),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.base,
            AppSpacing.base,
            MediaQuery.paddingOf(context).bottom > AppSpacing.xxl
                ? MediaQuery.paddingOf(context).bottom
                : AppSpacing.xxl,
          ),
          children: [
            _PageHero(
              pageName: connection.pageName,
              pagePictureUrl: connection.pagePictureUrl,
              subtitle: connection.subtitle,
              connected: connection.isConnected,
              expired: connection.isExpired,
              workflowLabel: workflow.destinationLabel,
              onTap: _openPage,
              onConnect: () => FacebookConnectionDialog.show(context),
            ),
            const SizedBox(height: AppSpacing.base),
            if (connection.offline || connection.isExpired) ...[
              FacebookConnectionBanner(
                offline: connection.offline,
                expired: connection.isExpired,
                onRetry: () => _refresh(force: true),
                onReconnect: () => FacebookConnectionDialog.show(context),
              ),
              const SizedBox(height: AppSpacing.base),
            ],
            if (!_insightsBannerDismissed &&
                refresher.lastErrorCode == 'permission') ...[
              AppCard(
                child: Row(
                  children: [
                    Icon(
                      Icons.lock_rounded,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Insights need read_insights.',
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Reconnect your Page to refresh insights.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => FacebookConnectionDialog.show(context),
                      child: const Text('Reconnect'),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() => _insightsBannerDismissed = true);
                      },
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.base),
            ],
            if (handoff != null) ...[
              _ReadyToPublishCard(
                handoff: handoff,
                pageName: connection.pageName,
                workflowLabel: workflow.destinationLabel,
                onPublish: () => _openHandoff(handoff),
                onSchedule: () => _openHandoff(handoff, schedule: true),
                onDismiss: () =>
                    ref.read(publishHandoffProvider.notifier).consume(),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: connection.isConnected ? _newPost : null,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('New blank post'),
                ),
              ),
            ] else
              _CreateCard(
                enabled: connection.isConnected,
                workflowLabel: workflow.destinationLabel,
                onCreate: _newPost,
                onConnect: () => FacebookConnectionDialog.show(context),
              ),
            const SizedBox(height: AppSpacing.base),
            _MonetizationCard(),
            const SizedBox(height: AppSpacing.base),
            _PerformanceCard(
              state: performance,
              topPosts: topPosts,
              onTap: _openPerformance,
            ),
            const SizedBox(height: AppSpacing.base),
            _BestTimeCard(
              slots: bestSlots,
              reason: bestReason,
              onSlot: _scheduleAt,
            ),
            const SizedBox(height: AppSpacing.base),
            _QuickActions(
              drafts: drafts.length,
              scheduled: scheduled.length,
              published: published.length,
              onDrafts: _openDrafts,
              onScheduled: () => _openHistory(tab: 'scheduled'),
              onPublished: () => _openHistory(tab: 'published'),
            ),
            if (nextScheduled != null) ...[
              const SizedBox(height: AppSpacing.lg),
              _SectionTitle(
                title: 'Up next',
                action: 'Scheduled',
                onAction: () => _openHistory(tab: 'scheduled'),
              ),
              const SizedBox(height: AppSpacing.sm),
              _ScheduledCard(
                record: nextScheduled,
                onTap: () => _openHistory(tab: 'scheduled'),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            _SectionTitle(
              title: 'Continue writing',
              action: (hasActiveDraft || continueDraft != null)
                  ? 'Drafts'
                  : null,
              onAction: _openDrafts,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (hasActiveDraft || continueDraft != null)
              _DraftCard(
                text: hasActiveDraft ? activeDraft.text : continueDraft!.text,
                pageName: hasActiveDraft
                    ? connection.pageName
                    : continueDraft!.pageName,
                mediaCount: hasActiveDraft
                    ? activeDraft.media.length
                    : continueDraft!.media.length,
                updatedAt: hasActiveDraft
                    ? DateTime.now()
                    : continueDraft!.updatedAt,
                storyEnabled: hasActiveDraft
                    ? activeDraft.storyEnabled
                    : continueDraft!.storyEnabled,
                onTap: () => _continueDraft(continueDraft),
              )
            else
              _EmptyCard(
                icon: Icons.edit_note_rounded,
                title: 'No drafts yet',
                description: 'Start a post and save it to finish later.',
                actionLabel: connection.isConnected ? 'New post' : null,
                onAction: connection.isConnected ? _newPost : null,
              ),
            if (failedStories >= 2) ...[
              const SizedBox(height: AppSpacing.base),
              AppCard(
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_stories_rounded,
                      size: 20,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '$failedStories Stories failed to publish.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: _retryAllStories,
                      child: const Text('Retry all'),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            _SectionTitle(
              title: 'Recent posts',
              action: published.isEmpty ? null : 'View all',
              onAction: () => _openHistory(tab: 'published'),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (recent.isEmpty)
              _EmptyCard(
                icon: Icons.public_rounded,
                title: 'Nothing published yet',
                description: 'Published and scheduled posts will show up here.',
                actionLabel: connection.isConnected ? 'Create a post' : null,
                onAction: connection.isConnected ? _newPost : null,
              )
            else
              AppCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Column(
                  children: [
                    for (final record in recent)
                      _RecentPostRow(
                        record: record,
                        onTap: () => _openHistory(tab: 'published'),
                        onRetryStory: () => _retryStory(record),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.lg),
            const _SectionTitle(title: 'Manage'),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Column(
                children: [
                  _ManageRow(
                    icon: Icons.drafts_outlined,
                    label: 'Drafts',
                    detail: '${drafts.length} saved',
                    onTap: _openDrafts,
                  ),
                  _ManageRow(
                    icon: Icons.history_rounded,
                    label: 'Published posts',
                    detail: '${published.length} posts',
                    onTap: () => _openHistory(tab: 'published'),
                  ),
                  _ManageRow(
                    icon: Icons.calendar_month_rounded,
                    label: 'Content calendar',
                    detail: 'Scheduled and published posts by day',
                    onTap: _openCalendar,
                  ),
                  _ManageRow(
                    icon: Icons.ios_share_rounded,
                    label: 'Export history',
                    detail: 'CSV or JSON of your local posts',
                    onTap: _exportHistory,
                  ),
                  _ManageRow(
                    icon: Icons.account_tree_outlined,
                    label: 'Publishing workflows',
                    detail: workflow.name,
                    onTap: _openWorkflows,
                  ),
                  _ManageRow(
                    icon: Icons.storage_rounded,
                    label: 'Storage',
                    detail: 'Thumbnails, drafts and temp photos',
                    onTap: () => FacebookStorageDialog.show(context),
                  ),
                  _ManageRow(
                    icon: Icons.monitor_heart_outlined,
                    label: 'Connection diagnostics',
                    detail: 'Redacted connection and sync events',
                    onTap: _openDiagnostics,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PageHero extends StatelessWidget {
  const _PageHero({
    required this.pageName,
    required this.pagePictureUrl,
    required this.subtitle,
    required this.connected,
    required this.expired,
    required this.workflowLabel,
    required this.onTap,
    required this.onConnect,
  });

  final String pageName;
  final String pagePictureUrl;
  final String subtitle;
  final bool connected;
  final bool expired;
  final String workflowLabel;
  final VoidCallback onTap;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: connected ? onTap : null,
      child: Row(
        children: [
          FacebookPageAvatar(
            pageName: pageName,
            pictureUrl: pagePictureUrl,
            size: 48,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pageName.trim().isEmpty ? 'No Page connected' : pageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: expired
                        ? theme.colorScheme.error
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Icon(
                      Icons.account_tree_outlined,
                      size: 13,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      workflowLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (!connected)
            TextButton(onPressed: onConnect, child: const Text('Connect'))
          else
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
        ],
      ),
    );
  }
}

class _CreateCard extends StatelessWidget {
  const _CreateCard({
    required this.enabled,
    required this.workflowLabel,
    required this.onCreate,
    required this.onConnect,
  });

  final bool enabled;
  final String workflowLabel;
  final VoidCallback onCreate;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      backgroundColor: theme.colorScheme.primaryContainer.withValues(
        alpha: 0.4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.send_rounded,
                color: theme.colorScheme.primary,
                size: 22,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  enabled ? 'Create a post' : 'Connect a Page to start',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            enabled
                ? '$workflowLabel · default workflow for this Page'
                : 'Paste a user or Page token once, then publish here.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          AppButton(
            label: enabled ? 'New post' : 'Connect Page',
            onPressed: enabled ? onCreate : onConnect,
          ),
        ],
      ),
    );
  }
}

class _ReadyToPublishCard extends StatelessWidget {
  const _ReadyToPublishCard({
    required this.handoff,
    required this.pageName,
    required this.workflowLabel,
    required this.onPublish,
    required this.onSchedule,
    required this.onDismiss,
  });

  final PublishHandoff handoff;
  final String pageName;
  final String workflowLabel;
  final VoidCallback onPublish;
  final VoidCallback onSchedule;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      backgroundColor: theme.colorScheme.primaryContainer.withValues(
        alpha: 0.35,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.mark_email_unread_rounded,
                color: theme.colorScheme.primary,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Ready to publish',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                constraints: const BoxConstraints.tightFor(
                  width: 48,
                  height: 48,
                ),
                onPressed: onDismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
          Text(
            handoff.snippet.isEmpty ? 'Generated post' : handoff.snippet,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          if (handoff.sourceDisplay.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Icon(
                  Icons.public_rounded,
                  size: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'From ${handoff.sourceDisplay}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xs),
          Text(
            [
              if (pageName.isNotEmpty) pageName,
              workflowLabel,
              if (handoff.uppercaseTitle) 'Uppercase title',
              if (handoff.hashtagCount > 0) '${handoff.hashtagCount} hashtags',
            ].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Publish now',
                  icon: Icons.facebook_rounded,
                  onPressed: onPublish,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                onPressed: onSchedule,
                icon: const Icon(Icons.schedule_rounded, size: 18),
                label: const Text('Schedule'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// "Show estimated earnings" toggle — default off, opt-in.
final facebookMonetizationEnabledProvider = Provider<bool>((ref) {
  return getIt<PreferencesService>().facebookMonetizationEnabled;
});

class _MonetizationCard extends ConsumerStatefulWidget {
  const _MonetizationCard();

  @override
  ConsumerState<_MonetizationCard> createState() => _MonetizationCardState();
}

class _MonetizationCardState extends ConsumerState<_MonetizationCard> {
  Future<void> _toggle(bool value) async {
    await getIt<PreferencesService>().setFacebookMonetizationEnabled(value);
    if (mounted) {
      ref.invalidate(facebookMonetizationEnabledProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = ref.watch(facebookMonetizationEnabledProvider);
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Show estimated earnings',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    enabled
                        ? 'Estimated income for the Page, refreshed with '
                              'Performance.'
                        : 'Off by default. Turning this on also requests '
                              'earnings data from Facebook.',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Switch(value: enabled, onChanged: (_) => _toggle(!enabled)),
          ],
        ),
      ),
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({
    required this.state,
    required this.topPosts,
    required this.onTap,
  });

  final FacebookPerformanceState state;
  final List<FacebookPostRecord> topPosts;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = state.data;
    final earnings = state.monetization;
    final deltas = data == null
        ? const <FacebookMetricDelta>[]
        : computePerformanceDeltas(
            current: data.currentTotals,
            previous: data.previousTotals,
          );
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Performance · ${state.days} days',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (state.loading)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (state.error != null && data == null)
            Text(
              state.error!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            )
          else if (data == null || !data.hasAny)
            Text(
              'No Page insights yet. They can take up to 24 hours.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else ...[
            Row(
              children: [
                Expanded(
                  child: _Metric(
                    label: 'Media views',
                    value: _compact(data.totalMediaViews),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Followers',
                    value: _compact(_latest(data)),
                  ),
                ),
                Expanded(
                  child: _Metric(
                    label: 'Engagements',
                    value: _compact(data.totalEngagements),
                  ),
                ),
              ],
            ),
            if (earnings != null && earnings.hasAny) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Estimated earnings · '
                '${_money(earnings.totalEarnings)} (Page currency)',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (state.error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                state.error!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ] else if (data.unavailableMetrics.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                data.unavailableReason != null
                    ? 'Media views unavailable: ${data.unavailableReason}'
                    : 'Some metrics are unavailable: '
                          '${data.unavailableMetrics.join(', ')}.',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (topPosts.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              _TopPostRow(record: topPosts.first),
            ],
            if (deltas.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Text.rich(
                TextSpan(
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  children: [
                    const TextSpan(text: 'vs last period'),
                    for (final delta in deltas) ...[
                      const TextSpan(text: ' · '),
                      TextSpan(text: '${delta.label} '),
                      TextSpan(
                        text: delta.value,
                        style: delta.negative
                            ? TextStyle(color: theme.colorScheme.error)
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  static String _compact(int? value) {
    if (value == null) return '—';
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}m';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
    return '$value';
  }

  static int? _latest(FacebookPageInsights data) {
    for (final point in data.points.reversed) {
      if (point.follows != null) return point.follows;
    }
    return null;
  }

  static String _money(double? value) {
    if (value == null) return '—';
    return value.toStringAsFixed(2);
  }
}

class _TopPostRow extends StatelessWidget {
  const _TopPostRow({required this.record});

  final FacebookPostRecord record;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = record.snippet.trim().isEmpty
        ? record.message.trim().split('\n').first
        : record.snippet.trim();
    final stats = _statsLine(record);
    return InkWell(
      onTap: record.hasOpenableFeedPost
          ? () => openFacebookPost(context, record)
          : null,
      borderRadius: AppSpacing.borderRadiusSm,
      child: Row(
        children: [
          Icon(
            Icons.leaderboard_rounded,
            size: 16,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text.isEmpty ? 'Photo post' : text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (stats.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Wrap(
                      spacing: AppSpacing.xs,
                      children: [
                        for (final stat in stats)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                stat.$1,
                                size: 13,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                stat.$2,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _BestTimeCard extends StatelessWidget {
  const _BestTimeCard({
    required this.slots,
    required this.reason,
    required this.onSlot,
  });

  final List<PostingTimeSlot> slots;
  final String? reason;
  final ValueChanged<DateTime> onSlot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 20,
                color: theme.colorScheme.tertiary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Best posting windows',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'Suggested from your own published posts · device time',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (slots.isEmpty)
            Text(
              reason ?? 'Not enough history yet.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          else
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                for (final slot in slots)
                  ActionChip(
                    avatar: Icon(
                      slot.confidence
                          ? Icons.trending_up_rounded
                          : Icons.hourglass_bottom_rounded,
                      size: 16,
                    ),
                    label: Text('${slot.label} · ${slot.detail}'),
                    onPressed: () =>
                        onSlot(BestTimeToPost.nextOccurrence(slot)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.drafts,
    required this.scheduled,
    required this.published,
    required this.onDrafts,
    required this.onScheduled,
    required this.onPublished,
  });

  final int drafts;
  final int scheduled;
  final int published;
  final VoidCallback onDrafts;
  final VoidCallback onScheduled;
  final VoidCallback onPublished;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          _CountAction(label: 'Drafts', value: drafts, onTap: onDrafts),
          _CountAction(
            label: 'Scheduled',
            value: scheduled,
            onTap: onScheduled,
          ),
          _CountAction(
            label: 'Published',
            value: published,
            onTap: onPublished,
          ),
        ],
      ),
    );
  }
}

class _CountAction extends StatelessWidget {
  const _CountAction({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final int value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: AppSpacing.borderRadiusSm,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Column(
            children: [
              Text(
                '$value',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    );
  }
}

class _ScheduledCard extends StatelessWidget {
  const _ScheduledCard({required this.record, required this.onTap});

  final FacebookPostRecord record;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            Icons.schedule_rounded,
            color: theme.colorScheme.tertiary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.snippet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${record.formattedScheduledTime} · '
                  '${_countdown(record.scheduledAt)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.tertiary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _DraftCard extends StatelessWidget {
  const _DraftCard({
    required this.text,
    required this.pageName,
    required this.mediaCount,
    required this.updatedAt,
    required this.storyEnabled,
    required this.onTap,
  });

  final String text;
  final String pageName;
  final int mediaCount;
  final DateTime updatedAt;
  final bool storyEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final caption = text.trim().isEmpty
        ? (mediaCount > 0 ? 'Photo post' : 'Empty draft')
        : text.trim().split('\n').first;
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Icon(
            Icons.edit_note_rounded,
            color: theme.colorScheme.primary,
            size: 22,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  caption,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  [
                    if (pageName.isNotEmpty) pageName,
                    if (mediaCount > 0) '$mediaCount photos',
                    if (storyEnabled) 'Story',
                    _relativeTime(updatedAt),
                  ].join(' · '),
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
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _RecentPostRow extends StatelessWidget {
  const _RecentPostRow({
    required this.record,
    required this.onTap,
    required this.onRetryStory,
  });

  final FacebookPostRecord record;
  final VoidCallback onTap;
  final VoidCallback onRetryStory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = _insightSummary(record);
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.borderRadiusMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Icon(
              Icons.public_rounded,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.snippet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    [
                      record.pageName,
                      record.formattedTime,
                      if (record.isStoryOnly) 'Story only',
                      if (stats.isNotEmpty) stats,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (record.storyFailed)
              TextButton(
                onPressed: onRetryStory,
                child: const Text('Retry Story'),
              )
            else if (record.storyPublished)
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: feedPostUri(record) == null
                    ? Icon(
                        Icons.auto_stories_rounded,
                        size: 16,
                        color: theme.colorScheme.primary,
                      )
                    : Semantics(
                        button: true,
                        label: 'Open the Facebook post for this Story',
                        child: InkResponse(
                          onTap: () => openFacebookPost(context, record),
                          radius: 20,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.auto_stories_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ManageRow extends StatelessWidget {
  const _ManageRow({
    required this.icon,
    required this.label,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, size: 20),
        title: Text(label),
        subtitle: Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        onTap: () {
          Haptics.lightImpact();
          onTap();
        },
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      child: Column(
        children: [
          Icon(icon, size: 26, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: AppSpacing.xs),
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

String _countdown(DateTime? at) {
  if (at == null) return '';
  final diff = at.difference(DateTime.now());
  if (diff.isNegative) return 'due now';
  if (diff.inDays > 0) return 'in ${diff.inDays}d ${diff.inHours % 24}h';
  if (diff.inHours > 0) return 'in ${diff.inHours}h ${diff.inMinutes % 60}m';
  return 'in ${diff.inMinutes}m';
}

String _relativeTime(DateTime at) {
  final diff = DateTime.now().difference(at);
  if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
  if (diff.inHours < 24) return '${diff.inHours}h ago';
  return '${diff.inDays}d ago';
}

/// One-line insight summary for a post row: the stat line when ready,
/// otherwise the state (loading / failed / empty) text.
String _insightSummary(FacebookPostRecord record) {
  switch (stateFor(record)) {
    case FacebookInsightState.loading:
      return 'Loading…';
    case FacebookInsightState.failed:
      return 'Couldn’t load · '
          '${record.insightsError ?? record.engagementError ?? 'unavailable'}';
    case FacebookInsightState.empty:
      return 'Facebook has no data yet. Can lag up to 24h.';
    case FacebookInsightState.ready:
      return _statsLine(record).map((stat) => stat.$2).join(' · ');
  }
}

List<(IconData, String)> _statsLine(FacebookPostRecord record) {
  String compact(int value) {
    if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}m';
    if (value >= 1000) return '${(value / 1000).toStringAsFixed(1)}k';
    return '$value';
  }

  final parts = <(IconData, String)>[
    if (record.uniqueViewers != null && record.uniqueViewers! > 0)
      (Icons.visibility_outlined, compact(record.uniqueViewers!)),
    if (record.impressions != null && record.uniqueViewers == null)
      (Icons.visibility_outlined, '${compact(record.impressions!)} (cached)'),
    if (record.reactions != null)
      (Icons.thumb_up_outlined, compact(record.reactions!)),
    if (record.comments != null)
      (Icons.chat_bubble_outline_rounded, compact(record.comments!)),
    if (record.shares != null)
      (Icons.ios_share_rounded, compact(record.shares!)),
  ];
  return parts;
}
