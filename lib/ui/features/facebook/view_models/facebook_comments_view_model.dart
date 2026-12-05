import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:oreamnos/core/di/injection.dart';
import 'package:oreamnos/data/services/facebook_comments_service.dart';
import 'package:oreamnos/data/services/facebook_expiry_signal.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/facebook_api_exception.dart';
import 'package:oreamnos/domain/models/facebook_comment.dart';

/// Test seams for the screen-scoped comments notifier.
final facebookCommentsServiceProvider = Provider<FacebookCommentsService>(
  (ref) => getIt<FacebookCommentsService>(),
);

final facebookCommentsPreferencesProvider = Provider<PreferencesService>(
  (ref) => getIt<PreferencesService>(),
);

/// One controller instance per post; released when the comments screen closes.
final facebookCommentsProvider = NotifierProvider.autoDispose
    .family<FacebookCommentsNotifier, FacebookCommentsState, String>(
      () => FacebookCommentsNotifier(),
    );

class FacebookCommentsState {
  const FacebookCommentsState({
    this.comments = const [],
    this.loading = false,
    this.loadingMore = false,
    this.busy = false,
    this.nextCursor,
    this.error,
    this.needsReconnect = false,
    this.permissionDenied = false,
    this.replies = const {},
    this.loadingReplyIds = const {},
    this.expandedReplyIds = const {},
    this.replyErrors = const {},
  });

  final List<FacebookComment> comments;
  final bool loading;
  final bool loadingMore;
  final bool busy;
  final String? nextCursor;
  final String? error;
  final bool needsReconnect;
  final bool permissionDenied;
  final Map<String, List<FacebookComment>> replies;
  final Set<String> loadingReplyIds;
  final Set<String> expandedReplyIds;
  final Map<String, String> replyErrors;

  bool get hasMore => nextCursor != null && nextCursor!.isNotEmpty;

  FacebookCommentsState copyWith({
    List<FacebookComment>? comments,
    bool? loading,
    bool? loadingMore,
    bool? busy,
    Object? nextCursor = _sentinel,
    Object? error = _sentinel,
    bool? needsReconnect,
    bool? permissionDenied,
    Map<String, List<FacebookComment>>? replies,
    Set<String>? loadingReplyIds,
    Set<String>? expandedReplyIds,
    Map<String, String>? replyErrors,
  }) {
    return FacebookCommentsState(
      comments: comments ?? this.comments,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      busy: busy ?? this.busy,
      nextCursor: nextCursor == _sentinel
          ? this.nextCursor
          : nextCursor as String?,
      error: error == _sentinel ? this.error : error as String?,
      needsReconnect: needsReconnect ?? this.needsReconnect,
      permissionDenied: permissionDenied ?? this.permissionDenied,
      replies: replies ?? this.replies,
      loadingReplyIds: loadingReplyIds ?? this.loadingReplyIds,
      expandedReplyIds: expandedReplyIds ?? this.expandedReplyIds,
      replyErrors: replyErrors ?? this.replyErrors,
    );
  }

  static const Object _sentinel = Object();
}

/// Screen-scoped comment moderation for one published post. Loads pages,
/// deduplicates by id, and applies reply/hide/delete actions only after Graph
/// success.
class FacebookCommentsNotifier
    extends AutoDisposeFamilyNotifier<FacebookCommentsState, String> {
  /// Riverpod injects the family argument before [build].
  String get postId => arg;

  FacebookCommentsService get _service =>
      ref.read(facebookCommentsServiceProvider);
  PreferencesService get _preferences =>
      ref.read(facebookCommentsPreferencesProvider);

  @override
  FacebookCommentsState build(String arg) => const FacebookCommentsState();

  Future<String?> _token() async {
    final token = await _preferences.getFacebookPageToken() ?? '';
    return token.isEmpty ? null : token;
  }

  Future<void> load() async {
    if (state.loading) return;
    state = state.copyWith(loading: true, error: null);
    final token = await _token();
    if (token == null) {
      state = state.copyWith(loading: false, error: 'Connect your Page first.');
      return;
    }
    try {
      final page = await _service.list(postId: postId, token: token);
      state = state.copyWith(
        loading: false,
        comments: page.comments,
        nextCursor: page.nextCursor,
        error: null,
        needsReconnect: false,
        permissionDenied: false,
      );
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(
        loading: false,
        error: e.message,
        needsReconnect: e.needsReconnect,
        permissionDenied: e.kind == FacebookApiErrorKind.permission,
      );
    } catch (_) {
      state = state.copyWith(
        loading: false,
        error: 'Could not load comments. Try again.',
      );
    }
  }

  Future<void> loadMore() async {
    if (state.loadingMore || !state.hasMore) return;
    state = state.copyWith(loadingMore: true, error: null);
    final token = await _token();
    if (token == null) {
      state = state.copyWith(
        loadingMore: false,
        error: 'Connect your Page first.',
      );
      return;
    }
    try {
      final page = await _service.list(
        postId: postId,
        token: token,
        after: state.nextCursor,
      );
      final seen = state.comments.map((c) => c.id).toSet();
      final merged = [
        ...state.comments,
        ...page.comments.where((c) => seen.add(c.id)),
      ];
      state = state.copyWith(
        loadingMore: false,
        comments: merged,
        nextCursor: page.nextCursor,
        error: null,
        permissionDenied: false,
      );
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(
        loadingMore: false,
        error: e.message,
        needsReconnect: e.needsReconnect,
        permissionDenied: e.kind == FacebookApiErrorKind.permission,
      );
    } catch (_) {
      state = state.copyWith(
        loadingMore: false,
        error: 'Could not load more comments.',
      );
    }
  }

  Future<void> refresh() => load();

  /// Expands or collapses the replies under [comment]. Replies are fetched
  /// lazily once and kept until the comment is replied to again.
  Future<void> toggleReplies(FacebookComment comment) async {
    final id = comment.id;
    if (state.expandedReplyIds.contains(id)) {
      state = state.copyWith(
        expandedReplyIds: {...state.expandedReplyIds}..remove(id),
      );
      return;
    }
    state = state.copyWith(expandedReplyIds: {...state.expandedReplyIds, id});
    if (!state.replies.containsKey(id)) {
      await _loadReplies(id);
    }
  }

  Future<void> retryReplies(FacebookComment comment) =>
      _loadReplies(comment.id);

  Future<void> _loadReplies(String commentId) async {
    if (state.loadingReplyIds.contains(commentId)) return;
    final token = await _token();
    if (token == null) {
      state = state.copyWith(
        replyErrors: {
          ...state.replyErrors,
          commentId: 'Connect your Page first.',
        },
      );
      return;
    }
    state = state.copyWith(
      loadingReplyIds: {...state.loadingReplyIds, commentId},
      replyErrors: {...state.replyErrors}..remove(commentId),
    );
    try {
      final page = await _service.fetchReplies(
        commentId: commentId,
        token: token,
      );
      state = state.copyWith(
        replies: {...state.replies, commentId: page.comments},
        loadingReplyIds: {...state.loadingReplyIds}..remove(commentId),
      );
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(
        loadingReplyIds: {...state.loadingReplyIds}..remove(commentId),
        replyErrors: {...state.replyErrors, commentId: e.message},
        needsReconnect: e.needsReconnect,
      );
    } catch (_) {
      state = state.copyWith(
        loadingReplyIds: {...state.loadingReplyIds}..remove(commentId),
        replyErrors: {
          ...state.replyErrors,
          commentId: 'Could not load replies. Try again.',
        },
      );
    }
  }

  Future<String?> reply(FacebookComment comment, String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) return 'Write a reply first.';
    final token = await _token();
    if (token == null) return 'Connect your Page first.';
    try {
      await _service.reply(
        commentId: comment.id,
        token: token,
        message: trimmed,
      );
      final wasExpanded = state.expandedReplyIds.contains(comment.id);
      state = state.copyWith(replies: {...state.replies}..remove(comment.id));
      await load();
      if (wasExpanded) await _loadReplies(comment.id);
      return null;
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(needsReconnect: e.needsReconnect);
      return e.message;
    } catch (_) {
      return 'Could not post the reply. Try again.';
    }
  }

  Future<String?> toggleHidden(FacebookComment comment) async {
    final token = await _token();
    if (token == null) return 'Connect your Page first.';
    final hidden = !comment.isHidden;
    try {
      await _service.setHidden(
        commentId: comment.id,
        token: token,
        hidden: hidden,
      );
      state = state.copyWith(
        comments: [
          for (final item in state.comments)
            item.id == comment.id ? item.copyWith(isHidden: hidden) : item,
        ],
      );
      return null;
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(needsReconnect: e.needsReconnect);
      return e.message;
    } catch (_) {
      return 'Could not update the comment. Try again.';
    }
  }

  Future<String?> delete(FacebookComment comment) async {
    final token = await _token();
    if (token == null) return 'Connect your Page first.';
    try {
      await _service.delete(commentId: comment.id, token: token);
      state = state.copyWith(
        comments: state.comments.where((c) => c.id != comment.id).toList(),
      );
      return null;
    } on FacebookApiException catch (e) {
      if (e.needsReconnect) FacebookExpirySignal.report();
      state = state.copyWith(needsReconnect: e.needsReconnect);
      return e.message;
    } catch (_) {
      return 'Could not delete the comment. Try again.';
    }
  }
}
