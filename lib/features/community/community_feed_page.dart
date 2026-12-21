import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../components/hocalist_loading_indicator.dart';
import '../../components/hocalist_motion.dart';
import '../../theme/adaptive_palette.dart';
import '../../theme/buyer_ui_foundation.dart';
import '../media/photo_bytes.dart';
import '../media/private_photo_gallery.dart';
import '../media/private_remote_image.dart';
import 'community_count.dart';
import 'community_direct_deal.dart';

const _communityPhotoLimit = 4;
const _communityTopics = {
  'buying_advice': 'Buying advice',
  'selling_tip': 'Selling tip',
  'meetup_tip': 'Meetup tip',
  'purchase_story': 'Purchase story',
};
const _reportReasons = {
  'spam': 'Spam or scam',
  'harassment': 'Harassment',
  'marketplace': 'Buying or selling in the Feed',
  'other': 'Something else',
};

enum _PostAction { save, unsave, hide, report, edit, delete }

enum _PostHistory {
  mine('My posts', 'community_my_posts_at', 'You haven’t posted yet.'),
  saved('Saved posts', 'community_saved_at', 'No saved posts to show.');

  const _PostHistory(this.label, this.rpc, this.emptyMessage);

  final String label;
  final String rpc;
  final String emptyMessage;
}

typedef _CommunityDraft = ({String body, String headline, String topic});

class CommunityFeedPage extends StatefulWidget {
  const CommunityFeedPage({
    required this.client,
    required this.sellerMode,
    this.focusPostId,
    this.onRepliesRouteChanged,
    super.key,
  });

  final SupabaseClient client;
  final bool sellerMode;
  final String? focusPostId;
  final void Function(Route<bool> route, bool open)? onRepliesRouteChanged;

  @override
  State<CommunityFeedPage> createState() => _CommunityFeedPageState();
}

class _CommunityFeedPageState extends State<CommunityFeedPage>
    with WidgetsBindingObserver {
  late Future<List<Map<String, dynamic>>> _posts;
  bool _wasAway = false;
  final _postActionsInProgress = <String>{};
  final _reportsInProgress = <String>{};
  final _likeInProgress = <String>{};
  final _likeChanges = <String, ({bool liked, int count})>{};
  final _communityPopups = <Route<dynamic>, Future<bool> Function()?>{};
  OverlayEntry? _feedShortcutOverlay;
  Route<dynamic>? _shortcutAnchor;
  bool _shortcutUpdateScheduled = false;
  bool _closingToFeed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _posts = _read('community_feed_at');
    _openFocusedThread();
  }

  @override
  void didUpdateWidget(covariant CommunityFeedPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusPostId != oldWidget.focusPostId) _openFocusedThread();
  }

  void _openFocusedThread() {
    final id = widget.focusPostId;
    if (id == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || widget.focusPostId != id) return;
      try {
        final row = await _request('community_thread_at', {'p_post': id});
        if (mounted && widget.focusPostId == id && row is Map) {
          await _openReplies(Map<String, dynamic>.from(row));
        }
      } catch (_) {
        if (mounted && widget.focusPostId == id) {
          _postMessage(
            'Could not open this discussion. Open Feed and try again.',
          );
        }
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _removeFeedShortcut();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) _wasAway = true;
    if (state == AppLifecycleState.resumed && _wasAway) {
      _wasAway = false;
      unawaited(_reload());
    }
  }

  Future<dynamic> _request(String function, [Map<String, dynamic>? params]) =>
      widget.client
          .schema('hocalist')
          .rpc(function, params: {...?params, 'p_lat': null, 'p_lon': null});

  Future<List<Map<String, dynamic>>> _read(
    String function, [
    Map<String, dynamic>? params,
  ]) async {
    final rows = await _request(function, params);
    return List<Map<String, dynamic>>.from(rows as List);
  }

  Future<void> _reload() async {
    final next = _read('community_feed_at');
    setState(() {
      _posts = next;
      _likeChanges.clear();
    });
    try {
      await next;
    } catch (_) {
      // The builder displays a retry affordance.
    }
  }

  Future<T?> _showCommunitySheet<T>({
    required WidgetBuilder builder,
    Color? backgroundColor,
    bool useSafeArea = false,
    Future<bool> Function()? confirmCloseToFeed,
  }) {
    final nested = _communityPopups.keys.any((route) => route.isActive);
    return _trackCommunityPopup(
      builder: (sheet) {
        final content = builder(sheet);
        if (!nested) return content;
        final media = MediaQuery.of(sheet);
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: math.max(
              0.0,
              media.size.height - media.viewPadding.top - 64,
            ),
          ),
          child: content,
        );
      },
      confirmCloseToFeed: confirmCloseToFeed,
      show: (trackedBuilder) => showModalBottomSheet<T>(
        context: context,
        sheetAnimationStyle: HocalistMotion.sheetStyle(context),
        isScrollControlled: true,
        useSafeArea: useSafeArea,
        backgroundColor: backgroundColor,
        builder: trackedBuilder,
      ),
    );
  }

  Future<T?> _showCommunityDialog<T>(WidgetBuilder builder) {
    return _trackCommunityPopup(
      builder: builder,
      show: (trackedBuilder) => showDialog<T>(
        context: context,
        useRootNavigator: false,
        builder: trackedBuilder,
      ),
    );
  }

  Future<T?> _trackCommunityPopup<T>({
    required WidgetBuilder builder,
    required Future<T?> Function(WidgetBuilder) show,
    Future<bool> Function()? confirmCloseToFeed,
  }) async {
    Route<T>? popup;
    try {
      return await show((context) {
        final route = ModalRoute.of<T>(context);
        if (popup == null && route != null) {
          popup = route;
          _communityPopups[route] = confirmCloseToFeed;
        }
        _scheduleFeedShortcutUpdate();
        return builder(context);
      });
    } finally {
      _communityPopups.remove(popup);
      _scheduleFeedShortcutUpdate();
    }
  }

  void _scheduleFeedShortcutUpdate() {
    if (!mounted || _shortcutUpdateScheduled) return;
    _shortcutUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _shortcutUpdateScheduled = false;
      if (!mounted) return;
      final active = _communityPopups.keys.where((route) => route.isActive);
      if (active.length < 2) {
        _removeFeedShortcut();
        return;
      }
      final anchor = active.last;
      final overlay = anchor.navigator?.overlay;
      if (overlay == null || identical(anchor, _shortcutAnchor)) return;

      _shortcutAnchor = anchor;
      final existing = _feedShortcutOverlay;
      if (existing != null) {
        // Move the existing entry above every popup without restarting its pulse.
        overlay.rearrange([existing], below: existing);
        return;
      }
      final entry = OverlayEntry(
        builder: (context) => Positioned(
          top: MediaQuery.viewPaddingOf(context).top + 8,
          left: 0,
          right: 0,
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: _CommunityFeedShortcut(onPressed: _closeToFeed),
            ),
          ),
        ),
      );
      _feedShortcutOverlay = entry;
      overlay.insert(entry);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _removeFeedShortcut() {
    final entry = _feedShortcutOverlay;
    _feedShortcutOverlay = null;
    _shortcutAnchor = null;
    entry?.remove();
    entry?.dispose();
  }

  Future<void> _closeToFeed() async {
    if (_closingToFeed) return;
    final stack = _communityPopups.keys
        .where((route) => route.isActive)
        .toList();
    if (stack.length < 2 || !stack.last.isCurrent) return;
    _closingToFeed = true;
    try {
      for (final route in stack.reversed) {
        final confirm = _communityPopups[route];
        if (confirm != null && !await confirm()) return;
      }
      if (!mounted || !stack.last.isCurrent) return;
      _removeFeedShortcut();
      for (final route in stack.reversed) {
        if (route.isActive) route.navigator?.removeRoute(route);
      }
    } finally {
      _closingToFeed = false;
    }
  }

  Future<void> _compose(
    String? post, {
    Map<String, dynamic>? editing,
    List<Uint8List> initialPhotos = const [],
  }) async {
    final composer = GlobalKey<_CommunityComposerState>();
    final published = await _showCommunitySheet<bool>(
      useSafeArea: true,
      confirmCloseToFeed: () async =>
          await composer.currentState?._confirmCloseToFeed() ?? false,
      builder: (context) => _CommunityComposer(
        key: composer,
        reply: post != null,
        sellerMode: widget.sellerMode,
        initialDraft: editing == null
            ? null
            : (
                body: editing['body'] as String,
                headline: editing['headline'] as String? ?? '',
                topic:
                    editing['topic'] as String? ?? _communityTopics.keys.first,
              ),
        initialPhotos: initialPhotos,
        publish: (id, draft, photos, acknowledge) async {
          if (post != null) {
            await _request('community_publish_at', {
              'p_id': id,
              'p_body': draft.body,
              'p_parent': post,
            });
          } else if (editing != null) {
            await widget.client
                .schema('hocalist')
                .rpc(
                  'community_edit_post',
                  params: {
                    'p_post': editing['id'],
                    'p_version': editing['edit_version'],
                    'p_body': draft.body,
                    'p_headline': draft.headline,
                    'p_topic': draft.topic,
                    'p_photos': photos
                        .map(base64Encode)
                        .toList(growable: false),
                  },
                );
          } else {
            await _request('community_publish_checked_at', {
              'p_id': id,
              'p_body': draft.body,
              'p_headline': draft.headline,
              'p_topic': draft.topic,
              'p_photos': photos.map(base64Encode).toList(growable: false),
              'p_acknowledge': acknowledge,
            });
          }
        },
      ),
    );
    if (published == true && mounted) await _reload();
  }

  void _postMessage(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _setPostPreference(String id, String action) async {
    await _request('community_post_preference_at', {
      'p_post': id,
      'p_action': action,
    });
    if (mounted) await _reload();
  }

  Future<void> _undoHide(String id) async {
    try {
      await _setPostPreference(id, 'unhide');
    } catch (_) {
      if (mounted) _postMessage('Could not restore this post. Try again.');
    }
  }

  Future<void> _showPostHistory() async {
    var history = _PostHistory.mine;
    Future<List<Map<String, dynamic>>>? posts;
    final thumbnails = <(String, Object?), Future<Uint8List>>{};
    await _showCommunitySheet<void>(
      backgroundColor: Colors.transparent,
      builder: (sheet) => StatefulBuilder(
        builder: (context, updateSheet) {
          Future<List<Map<String, dynamic>>> refresh() {
            if (!context.mounted) return Future.value([]);
            final next = _read(history.rpc);
            updateSheet(() => posts = next);
            return next;
          }

          return BuyerModalSheet(
            title: 'Post history',
            onClose: () => Navigator.pop(sheet),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DefaultTabController(
                  length: _PostHistory.values.length,
                  child: TabBar(
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: HocalistPalette.text(
                      context,
                      BuyerUiTokens.action,
                    ),
                    tabs: [
                      for (final tab in _PostHistory.values)
                        Tab(text: tab.label),
                    ],
                    onTap: (index) {
                      final next = _PostHistory.values[index];
                      if (history == next) return;
                      updateSheet(() {
                        history = next;
                        posts = _read(next.rpc);
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                FutureBuilder(
                  key: ValueKey(history),
                  future: posts ??= _read(history.rpc),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return TextButton(
                        onPressed: refresh,
                        child: const Text('Could not load posts. Retry'),
                      );
                    }
                    final rows = snapshot.data;
                    if (rows == null) {
                      return const Center(child: HocalistLoadingIndicator());
                    }
                    if (rows.isEmpty) return Text(history.emptyMessage);
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .55,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        primary: false,
                        padding: EdgeInsets.zero,
                        itemCount: rows.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final post = rows[index];
                          final id = post['id'] as String;
                          return _PostHistoryRow(
                            key: ValueKey(id),
                            post: post,
                            thumbnail: _communityPhotoCount(post) == 0
                                ? null
                                : thumbnails.putIfAbsent((
                                    id,
                                    post['edit_version'],
                                  ), () => _readPhoto(id, 0)),
                            onOpen: () => _showHistoryPost(post, refresh),
                            onMenu: () =>
                                _showPostActions(post, refreshHistory: refresh),
                          );
                        },
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showHistoryPost(
    Map<String, dynamic> post,
    Future<List<Map<String, dynamic>>> Function() refreshHistory,
  ) async {
    Future<Map<String, dynamic>?>? refreshedPost;
    await _showCommunitySheet<void>(
      backgroundColor: Colors.transparent,
      builder: (sheet) => StatefulBuilder(
        builder: (context, updateSheet) => BuyerModalSheet(
          title: 'Post details',
          onClose: () => Navigator.pop(sheet),
          child: FutureBuilder(
            future: refreshedPost,
            initialData: post,
            builder: (context, snapshot) {
              final current = snapshot.hasError ? post : snapshot.data;
              if (current == null) {
                return const Text('This post is no longer available.');
              }
              return _postCard(
                context,
                current,
                showActions: false,
                fullDescription: true,
                refreshHistory: () {
                  if (!context.mounted) return;
                  updateSheet(() {
                    refreshedPost = refreshHistory().then(
                      (rows) => rows
                          .where((row) => row['id'] == post['id'])
                          .firstOrNull,
                    );
                  });
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _showPostActions(
    Map<String, dynamic> post, {
    VoidCallback? refreshHistory,
  }) async {
    final actions = <(_PostAction, IconData, String)>[
      if (post['is_author'] == true) ...[
        (_PostAction.edit, Icons.edit_outlined, 'Edit post'),
        (_PostAction.delete, Icons.delete_outline, 'Delete post'),
      ] else ...[
        if (post['saved'] == true)
          (_PostAction.unsave, Icons.bookmark_remove_outlined, 'Unsave post')
        else
          (_PostAction.save, Icons.bookmark_border, 'Save post'),
        if (refreshHistory == null)
          (_PostAction.hide, Icons.visibility_off_outlined, 'Hide post'),
        (_PostAction.report, Icons.flag_outlined, 'Report post'),
      ],
    ];
    final selected = await _showCommunitySheet<_PostAction>(
      backgroundColor: Colors.transparent,
      builder: (sheet) => BuyerModalSheet(
        title: 'Post actions',
        icon: Icons.more_horiz,
        onClose: () => Navigator.pop(sheet),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (action, icon, label) in actions)
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                onTap: () => Navigator.pop(sheet, action),
              ),
          ],
        ),
      ),
    );
    if (mounted && selected != null) {
      await _handlePostAction(post, selected);
      if (selected == _PostAction.unsave ||
          selected == _PostAction.edit ||
          selected == _PostAction.delete) {
        refreshHistory?.call();
      }
    }
  }

  Future<void> _handlePostAction(
    Map<String, dynamic> post,
    _PostAction action,
  ) async {
    final id = post['id'] as String;
    if (_postActionsInProgress.contains(id)) return;
    setState(() => _postActionsInProgress.add(id));
    try {
      switch (action) {
        case _PostAction.save:
        case _PostAction.unsave:
        case _PostAction.hide:
          await _setPostPreference(id, action.name);
          if (!mounted) return;
          switch (action) {
            case _PostAction.save:
              _postMessage('Post saved.');
            case _PostAction.unsave:
              _postMessage('Post unsaved.');
            default:
              _postMessage(
                'Post hidden from your Feed.',
                action: SnackBarAction(
                  label: 'Undo',
                  onPressed: () => _undoHide(id),
                ),
              );
          }
        case _PostAction.report:
          await _reportCommunityContent(id);
        case _PostAction.edit:
          final count = (post['photo_count'] as num?)?.toInt() ?? 0;
          final photos = await Future.wait(
            List.generate(count, (position) => _readPhoto(id, position)),
          );
          if (mounted)
            await _compose(null, editing: post, initialPhotos: photos);
        case _PostAction.delete:
          final confirmed = await _showCommunityDialog<bool>(
            (context) => AlertDialog(
              title: const Text('Delete this post?'),
              content: const Text('This also removes its photos and replies.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Delete post'),
                ),
              ],
            ),
          );
          if (!mounted || confirmed != true) return;
          await widget.client
              .schema('hocalist')
              .rpc('community_delete_post', params: {'p_post': id});
          if (!mounted) return;
          await _reload();
          if (mounted) _postMessage('Post deleted.');
      }
    } catch (_) {
      if (mounted) _postMessage('Could not complete that action. Try again.');
    } finally {
      if (mounted) setState(() => _postActionsInProgress.remove(id));
    }
  }

  Future<void> _reportCommunityContent(String postId, {String? replyId}) async {
    final targetId = replyId ?? postId;
    if (!_reportsInProgress.add(targetId)) return;
    try {
      final reason = await _showCommunityDialog<String>(
        (context) => SimpleDialog(
          title: Text(
            replyId == null
                ? 'Why are you reporting this post?'
                : 'Why are you reporting this reply?',
          ),
          children: [
            for (final reason in _reportReasons.entries)
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, reason.key),
                child: Text(reason.value),
              ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      );
      if (!mounted || reason == null) return;
      await _request(
        replyId == null
            ? 'community_report_post_at'
            : 'community_report_reply_at',
        {
          'p_post': postId,
          'p_reason': reason,
          if (replyId != null) 'p_reply': replyId,
        },
      );
      if (mounted) _postMessage('Report submitted. See updates in Your cases.');
    } catch (_) {
      if (mounted) _postMessage('Could not submit the report. Try again.');
    } finally {
      _reportsInProgress.remove(targetId);
    }
  }

  Future<Uint8List> _readPhoto(String postId, int position) async {
    final image = await _request('community_photo_index_at', {
      'p_post': postId,
      'p_position': position,
    });
    if (image is! String) throw StateError('Photo unavailable');
    return base64Decode(image);
  }

  Future<void> _like(String id, bool liked) async {
    if (_likeInProgress.contains(id)) return;
    setState(() => _likeInProgress.add(id));
    try {
      final count = await _request('community_like_at', {
        'p_post': id,
        'p_liked': liked,
      });
      if (mounted)
        setState(() => _likeChanges[id] = (liked: liked, count: count as int));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not update the like. Refresh Feed and try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _likeInProgress.remove(id));
    }
  }

  Future<void> _openReplies(Map<String, dynamic> post) async {
    final id = post['id'] as String;
    final replies = _read('community_replies_at', {'p_post': id});
    var changingTakeaway = false;
    Route<bool>? repliesRoute;
    final onRouteChanged = widget.onRepliesRouteChanged;
    final compose = await _showCommunitySheet<bool>(
      useSafeArea: true,
      builder: (context) {
        final route = ModalRoute.of<bool>(context);
        if (repliesRoute == null && route != null) {
          repliesRoute = route;
          onRouteChanged?.call(route, true);
        }
        return FractionallySizedBox(
          heightFactor: .78,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Replies',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      tooltip: 'Close replies',
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: FutureBuilder(
                    future: replies,
                    builder: (context, snapshot) {
                      if (snapshot.hasError)
                        return const Center(
                          child: Text(
                            'This discussion is unavailable. Close it and try again.',
                          ),
                        );
                      if (!snapshot.hasData)
                        return const Center(child: HocalistLoadingIndicator());
                      final rows = snapshot.data!;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            (post['headline'] ?? post['body']) as String,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const Divider(),
                          Expanded(
                            child: rows.isEmpty
                                ? const Center(
                                    child: Text('Be the first to reply.'),
                                  )
                                : ListView.separated(
                                    itemCount: rows.length,
                                    separatorBuilder: (_, _) => const Divider(),
                                    itemBuilder: (context, index) => Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 8,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          _CommunityMessage(
                                            row: rows[index],
                                            trailing:
                                                rows[index]['is_author'] ==
                                                    false
                                                ? IconButton(
                                                    tooltip: 'Report reply',
                                                    icon: const Icon(
                                                      Icons.flag_outlined,
                                                    ),
                                                    onPressed: () =>
                                                        _reportCommunityContent(
                                                          id,
                                                          replyId:
                                                              rows[index]['id']
                                                                  as String,
                                                        ),
                                                  )
                                                : null,
                                          ),
                                          if (post['is_author'] == true)
                                            TextButton.icon(
                                              icon: const Icon(
                                                Icons.push_pin_outlined,
                                                size: 17,
                                              ),
                                              label: Text(
                                                post['takeaway_reply_id'] ==
                                                        rows[index]['id']
                                                    ? 'Remove takeaway'
                                                    : 'Set as takeaway',
                                              ),
                                              onPressed: () async {
                                                if (changingTakeaway) return;
                                                changingTakeaway = true;
                                                try {
                                                  final replyId =
                                                      rows[index]['id'];
                                                  await _request(
                                                    'community_set_takeaway_at',
                                                    {
                                                      'p_post': id,
                                                      'p_reply':
                                                          post['takeaway_reply_id'] ==
                                                              replyId
                                                          ? null
                                                          : replyId,
                                                    },
                                                  );
                                                  if (context.mounted)
                                                    Navigator.pop(context);
                                                  if (mounted) await _reload();
                                                } catch (_) {
                                                  if (context.mounted) {
                                                    ScaffoldMessenger.of(
                                                      context,
                                                    ).showSnackBar(
                                                      const SnackBar(
                                                        content: Text(
                                                          'Could not update the takeaway. Try again.',
                                                        ),
                                                      ),
                                                    );
                                                  }
                                                } finally {
                                                  changingTakeaway = false;
                                                }
                                              },
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                          SafeArea(
                            top: false,
                            child: BuyerPrimaryButton(
                              label: 'Write a reply',
                              onPressed: () => Navigator.pop(context, true),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (repliesRoute case final route?) onRouteChanged?.call(route, false);
    if (compose == true && mounted) await _compose(id);
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder(
        future: _posts,
        builder: (context, snapshot) {
          final posts = snapshot.connectionState == ConnectionState.done
              ? snapshot.data ?? const <Map<String, dynamic>>[]
              : const <Map<String, dynamic>>[];
          return ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            itemCount: posts.isEmpty ? 2 : posts.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Community',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w900),
                            ),
                            Text(
                              'Advice for buying and selling locally.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        hint:
                            'Press and hold to open saved posts or your posts',
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: HocalistPalette.text(
                              context,
                              BuyerUiTokens.action,
                            ),
                            side: BorderSide(
                              color: HocalistPalette.text(
                                context,
                                BuyerUiTokens.action,
                              ),
                            ),
                          ),
                          onPressed:
                              snapshot.hasData &&
                                  snapshot.connectionState ==
                                      ConnectionState.done
                              ? () => _compose(null)
                              : null,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('New post'),
                          onLongPress: _showPostHistory,
                        ),
                      ),
                    ],
                  ),
                );
              }
              if (posts.isEmpty) {
                return Center(
                  child: snapshot.hasError
                      ? TextButton(
                          onPressed: _reload,
                          child: const Text('Could not load posts. Retry'),
                        )
                      : snapshot.connectionState == ConnectionState.waiting
                      ? const HocalistLoadingIndicator()
                      : const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No posts to show yet. You can still share a thought.',
                          ),
                        ),
                );
              }
              return _postCard(context, posts[index - 1]);
            },
          );
        },
      ),
    );
  }

  Widget _postCard(
    BuildContext context,
    Map<String, dynamic> post, {
    VoidCallback? refreshHistory,
    bool showActions = true,
    bool fullDescription = false,
  }) {
    final id = post['id'] as String;
    final changed = _likeChanges[id];
    final liked = changed?.liked ?? (post['liked'] == true);
    final likeCount = changed?.count ?? (post['likes'] as num).toInt();
    final replyCount = (post['replies'] as num).toInt();
    final takeaway = post['takeaway'] as String?;
    final photoCount = _communityPhotoCount(post);
    return Container(
      key: ValueKey(id),
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 7),
      decoration: BoxDecoration(
        color: HocalistPalette.surface(context, BuyerUiTokens.surface),
        border: Border.all(
          color: HocalistPalette.border(context, BuyerUiTokens.border),
        ),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _CommunityMessage(
            row: post,
            post: true,
            fullDescription: fullDescription,
            trailing: !showActions
                ? null
                : IconButton(
                    tooltip: 'More post options',
                    icon: const Icon(Icons.more_horiz),
                    onPressed: _postActionsInProgress.contains(id)
                        ? null
                        : () => _showPostActions(
                            post,
                            refreshHistory: refreshHistory,
                          ),
                  ),
          ),
          if (photoCount > 0) ...[
            const SizedBox(height: 12),
            _CommunityPostGallery(
              key: ValueKey((id, post['edit_version'])),
              count: photoCount,
              load: (position) => _readPhoto(id, position),
              showViewer: _showCommunityDialog<void>,
            ),
          ],
          if (takeaway != null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: HocalistPalette.surface(
                  context,
                  BuyerUiTokens.activeSurface,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Community takeaway',
                    style: TextStyle(
                      color: HocalistPalette.text(
                        context,
                        BuyerUiTokens.action,
                      ),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(takeaway),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          Row(
            children: [
              Expanded(
                child: IconButton(
                  key: ValueKey('community-like-$id'),
                  tooltip:
                      '${liked ? 'Unlike' : 'Like'} post ($likeCount ${likeCount == 1 ? 'like' : 'likes'})',
                  isSelected: liked,
                  selectedIcon: _CommunityCountIcon(
                    icon: Icons.thumb_up_alt,
                    count: likeCount,
                    color: HocalistPalette.text(context, BuyerUiTokens.action),
                  ),
                  icon: _CommunityCountIcon(
                    icon: Icons.thumb_up_alt_outlined,
                    count: likeCount,
                  ),
                  onPressed: _likeInProgress.contains(id)
                      ? null
                      : () async {
                          await _like(id, !liked);
                          refreshHistory?.call();
                        },
                ),
              ),
              Container(
                width: 1,
                height: 22,
                color: HocalistPalette.border(context, BuyerUiTokens.border),
              ),
              Expanded(
                child: IconButton(
                  key: ValueKey('community-reply-$id'),
                  tooltip:
                      'Reply ($replyCount ${replyCount == 1 ? 'reply' : 'replies'})',
                  onPressed: () async {
                    await _openReplies(post);
                    refreshHistory?.call();
                  },
                  icon: _CommunityCountIcon(
                    icon: Icons.chat_bubble_outline,
                    count: replyCount,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

int _communityPhotoCount(Map<String, dynamic> post) =>
    (post['photo_count'] as num?)?.toInt() ??
    (post['has_photo'] == true ? 1 : 0);

class _CommunityCountIcon extends StatelessWidget {
  const _CommunityCountIcon({
    required this.icon,
    required this.count,
    this.color,
  });

  final IconData icon;
  final int count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 6),
          ExcludeSemantics(
            child: Text(
              formatCommunityCount(count),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommunityFeedShortcut extends StatefulWidget {
  const _CommunityFeedShortcut({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_CommunityFeedShortcut> createState() => _CommunityFeedShortcutState();
}

class _CommunityFeedShortcutState extends State<_CommunityFeedShortcut>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (HocalistMotion.reduced(context)) {
      _motion.value = 1;
    } else if (_motion.isDismissed) {
      _motion.forward();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _motion,
      child: IconButton.filled(
        tooltip: 'Back to Feed',
        onPressed: widget.onPressed,
        style: IconButton.styleFrom(
          minimumSize: const Size.square(48),
          backgroundColor: HocalistPalette.surface(
            context,
            BuyerUiTokens.activeSurface,
          ),
          foregroundColor: HocalistPalette.text(context, BuyerUiTokens.action),
        ),
        icon: const Icon(Icons.feed_outlined),
      ),
      builder: (context, child) {
        final wave = math.sin(_motion.value * 2 * math.pi);
        return Transform.scale(
          scale: 1 + .055 * wave * wave,
          transformHitTests: false,
          child: child,
        );
      },
    );
  }
}

class _PostHistoryRow extends StatelessWidget {
  const _PostHistoryRow({
    required this.post,
    required this.thumbnail,
    required this.onOpen,
    required this.onMenu,
    super.key,
  });

  final Map<String, dynamic> post;
  final Future<Uint8List>? thumbnail;
  final VoidCallback onOpen;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final topic = _communityTopics[post['topic']];
    final date = MaterialLocalizations.of(
      context,
    ).formatShortDate(DateTime.parse(post['created_at'] as String).toLocal());
    const size = 54.0;
    final placeholder = ColoredBox(
      color: HocalistPalette.surface(context, BuyerUiTokens.activeSurface),
      child: Icon(
        thumbnail == null ? Icons.description_outlined : Icons.image_outlined,
        color: HocalistPalette.text(context, BuyerUiTokens.action),
      ),
    );
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: size,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: thumbnail == null
                          ? placeholder
                          : FutureBuilder<Uint8List>(
                              future: thumbnail,
                              builder: (context, snapshot) {
                                final bytes = snapshot.data;
                                return bytes == null
                                    ? placeholder
                                    : Image.memory(
                                        bytes,
                                        fit: BoxFit.cover,
                                        cacheWidth:
                                            (size *
                                                    MediaQuery.devicePixelRatioOf(
                                                      context,
                                                    ))
                                                .round(),
                                        excludeFromSemantics: true,
                                        errorBuilder: (_, _, _) => placeholder,
                                      );
                              },
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          (post['headline'] ?? post['body']) as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          [topic, date].whereType<String>().join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'More post options',
          onPressed: onMenu,
          icon: const Icon(Icons.more_horiz),
        ),
      ],
    );
  }
}

class _CommunityMessage extends StatelessWidget {
  const _CommunityMessage({
    required this.row,
    this.post = false,
    this.trailing,
    this.fullDescription = false,
  });

  final Map<String, dynamic> row;
  final bool post;
  final Widget? trailing;
  final bool fullDescription;

  @override
  Widget build(BuildContext context) {
    final name = row['author_name'] as String;
    final time = DateTime.parse(row['created_at'] as String).toLocal();
    final clock = MaterialLocalizations.of(context);
    final age = DateTime.now().difference(time);
    final when = age.inDays >= 7
        ? clock.formatShortDate(time)
        : age.inDays > 0
        ? '${age.inDays}d ago'
        : age.inHours > 0
        ? '${age.inHours}h ago'
        : age.inMinutes > 0
        ? '${age.inMinutes}m ago'
        : 'Just now';
    final avatar = row['avatar_media_id'] as String?;
    final headline = row['headline'] as String?;
    final topic = post ? _communityTopics[row['topic']] : null;
    final initials = CircleAvatar(
      radius: 19,
      child: Text(name.characters.first.toUpperCase()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (avatar == null)
              initials
            else
              ClipOval(
                child: PrivateRemoteImage(
                  id: avatar,
                  size: 38,
                  previewOnTap: false,
                  placeholder: initials,
                ),
              ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '· $when',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  if (topic != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      topic,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: HocalistPalette.text(
                          context,
                          BuyerUiTokens.action,
                        ),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
        const SizedBox(height: 10),
        if (post && headline != null) ...[
          Text(
            headline,
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
        ],
        if (post && !fullDescription)
          _CommunityDescription(
            key: ValueKey(row['id']),
            text: row['body'] as String,
          )
        else
          Text(row['body'] as String),
      ],
    );
  }
}

class _CommunityDescription extends StatefulWidget {
  const _CommunityDescription({required this.text, super.key});

  final String text;

  @override
  State<_CommunityDescription> createState() => _CommunityDescriptionState();
}

class _CommunityDescriptionState extends State<_CommunityDescription> {
  bool _expanded = false;

  void _toggle() => setState(() => _expanded = !_expanded);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final style = DefaultTextStyle.of(context).style;
      final measurement = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
        maxLines: 2,
      )..layout(maxWidth: bounds.maxWidth);
      final overflows = measurement.didExceedMaxLines;
      final twoLineHeight = measurement.height;
      final thirdLinePeek = measurement.preferredLineHeight * .52;
      measurement.dispose();

      if (!overflows) return Text(widget.text);

      final previewHeight = twoLineHeight + thirdLinePeek;
      return Semantics(
        button: true,
        expanded: _expanded,
        label: widget.text,
        hint: _expanded ? 'Collapse description' : 'Show full description',
        onTap: _toggle,
        excludeSemantics: true,
        child: InkWell(
          onTap: _toggle,
          child: _expanded
              ? Text(widget.text)
              : ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [
                      Colors.white,
                      Colors.white,
                      Colors.transparent,
                    ],
                    stops: [0, twoLineHeight / previewHeight, 1],
                  ).createShader(rect),
                  child: ClipRect(
                    child: SizedBox(
                      width: bounds.maxWidth,
                      height: previewHeight,
                      child: OverflowBox(
                        alignment: AlignmentDirectional.topStart,
                        minHeight: 0,
                        maxHeight: double.infinity,
                        child: Text(
                          widget.text,
                          maxLines: 3,
                          overflow: TextOverflow.clip,
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      );
    },
  );
}

class _CommunityPostGallery extends StatefulWidget {
  const _CommunityPostGallery({
    required this.count,
    required this.load,
    required this.showViewer,
    super.key,
  });

  final int count;
  final Future<Uint8List> Function(int position) load;
  final Future<void> Function(WidgetBuilder) showViewer;

  @override
  State<_CommunityPostGallery> createState() => _CommunityPostGalleryState();
}

class _CommunityPostGalleryState extends State<_CommunityPostGallery> {
  final _pages = PageController(keepPage: false);
  int _index = 0;

  Future<Uint8List> _read(String index) => widget.load(int.parse(index));

  Future<void> _expand(int initialIndex) async {
    var selected = initialIndex;
    final count = widget.count;
    final load = widget.load;
    await widget.showViewer(
      (_) => PrivatePhotoGallery(
        ids: List.generate(count, (index) => '$index'),
        initialIndex: initialIndex,
        onPageChanged: (index) => selected = index,
        read: (id) => load(int.parse(id)),
      ),
    );
    if (mounted && _pages.hasClients && selected != _index) {
      _pages.jumpToPage(selected);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: LayoutBuilder(
            builder: (context, bounds) => PageView.builder(
              controller: _pages,
              itemCount: widget.count,
              onPageChanged: (index) => setState(() => _index = index),
              itemBuilder: (context, index) => PrivateRemoteImage(
                id: '$index',
                size: bounds.maxWidth,
                height: bounds.maxHeight,
                read: _read,
                onPhotoTap: () => _expand(index),
              ),
            ),
          ),
        ),
      ),
      if (widget.count > 1)
        PositionedDirectional(
          bottom: 9,
          end: 9,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xb3000000),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: Text(
                  '${_index + 1} of ${widget.count}',
                  semanticsLabel: 'Post photo ${_index + 1} of ${widget.count}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

Uint8List _prepareCommunityPhoto(Uint8List original) {
  const maxBytes = 256 * 1024;
  try {
    return preparePrivatePhoto(
      original,
      maxDimension: 1024,
      quality: 78,
      maxBytes: maxBytes,
    );
  } on StateError catch (error) {
    if (error.message != 'image_too_large') rethrow;
    return preparePrivatePhoto(
      original,
      maxDimension: 720,
      quality: 68,
      maxBytes: maxBytes,
    );
  }
}

class _CommunityComposer extends StatefulWidget {
  const _CommunityComposer({
    required this.reply,
    required this.sellerMode,
    required this.publish,
    this.initialDraft,
    this.initialPhotos = const [],
    super.key,
  });

  final bool reply;
  final bool sellerMode;
  final _CommunityDraft? initialDraft;
  final List<Uint8List> initialPhotos;
  final Future<void> Function(
    String id,
    _CommunityDraft draft,
    List<Uint8List> photos,
    bool acknowledge,
  )
  publish;

  @override
  State<_CommunityComposer> createState() => _CommunityComposerState();
}

class _CommunityComposerState extends State<_CommunityComposer> {
  final _controller = TextEditingController();
  final _headline = TextEditingController();
  String _topic = _communityTopics.keys.first;
  String? _attemptId;
  _CommunityDraft? _attemptDraft;
  final _photos = <Uint8List>[];
  bool _picking = false;
  bool _sending = false;
  String? _error;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    if (widget.initialDraft case final draft?) {
      _controller.text = draft.body;
      _headline.text = draft.headline;
      _topic = draft.topic;
      _photos.addAll(widget.initialPhotos);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _headline.dispose();
    super.dispose();
  }

  bool get _canPublish =>
      !_sending &&
      !_picking &&
      _controller.text.trim().isNotEmpty &&
      (widget.reply || _headline.text.trim().isNotEmpty);

  Future<bool> _confirmCloseToFeed() async {
    if (_sending || _picking) return false;
    final initial = widget.initialDraft;
    final hasChanges =
        _controller.text.trim() != (initial?.body.trim() ?? '') ||
        _headline.text.trim() != (initial?.headline.trim() ?? '') ||
        (initial != null && _topic != initial.topic) ||
        !listEquals(_photos, widget.initialPhotos);
    if (!hasChanges) return true;
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Discard your draft?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Discard draft'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _submit({bool acknowledge = false}) async {
    if (!_canPublish) return;
    final draft = (
      body: _controller.text.trim(),
      headline: _headline.text.trim(),
      topic: _topic,
    );
    if (draft != _attemptDraft) {
      _attemptId = const Uuid().v4();
      _attemptDraft = draft;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      if (!acknowledge &&
          suggestsCommunityDirectDeal('${draft.headline}\n${draft.body}')) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(
              widget.sellerMode ? 'Keep deals on Hocalist' : 'Buyer rewards',
            ),
            content: Text(
              widget.sellerMode
                  ? sellerDirectDealWarning
                  : buyerDirectDealReminder,
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Continue'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        if (proceed != true) {
          setState(() => _sending = false);
          return;
        }
      }
      await widget.publish(
        _attemptId!,
        draft,
        List.unmodifiable(_photos),
        acknowledge,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      final code = error is PostgrestException ? error.code : null;
      if (code == 'HC001') {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Similar post'),
            content: const Text(
              'This looks like a post you just shared. If you’re adding something new, you can post it anyway.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Keep editing'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Post anyway'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        setState(() => _sending = false);
        if (proceed == true) await _submit(acknowledge: true);
        return;
      }
      setState(() {
        _error = switch (code) {
          'HC002' =>
            'You just shared a post like this. Edit your draft or update the original post.',
          _ => 'Could not save. Your draft is still here.',
        };
        _sending = false;
      });
    }
  }

  Future<void> _pickPhotos() async {
    final remaining = _communityPhotoLimit - _photos.length;
    if (_picking || _sending || remaining <= 0) return;
    setState(() {
      _picking = true;
      _photoError = null;
    });
    try {
      final picked = await ImagePicker().pickMultiImage(
        limit: remaining,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
        requestFullMetadata: false,
      );
      if (picked.isEmpty) return;
      final images = <Uint8List>[];
      for (final file in picked.take(remaining)) {
        images.add(
          await compute(_prepareCommunityPhoto, await file.readAsBytes()),
        );
      }
      if (mounted)
        setState(() {
          _photos.addAll(images);
          _attemptDraft = null;
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _photoError = 'Could not add this photo. Try another image.',
        );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.initialDraft != null;
    final title = editing
        ? 'Edit post'
        : (widget.reply ? 'Write a reply' : 'New post');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : () => Navigator.pop(context),
                    tooltip: 'Close composer',
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (!widget.reply) ...[
                DropdownButtonFormField<String>(
                  initialValue: _topic,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Topic',
                    border: OutlineInputBorder(),
                  ),
                  items: _communityTopics.entries
                      .map(
                        (entry) => DropdownMenuItem(
                          value: entry.key,
                          child: Text(entry.value),
                        ),
                      )
                      .toList(),
                  onChanged: _sending
                      ? null
                      : (value) {
                          if (value != null) setState(() => _topic = value);
                        },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _headline,
                  maxLength: 120,
                  minLines: 1,
                  maxLines: 2,
                  enabled: !_sending,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Headline',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
              TextField(
                key: const Key('community-composer-text'),
                controller: _controller,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                enabled: !_sending,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: widget.reply
                      ? 'Your reply'
                      : 'What’s on your mind?',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                ),
              ),
              if (!widget.reply) ...[
                if (_photos.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (index, bytes) in _photos.indexed)
                        SizedBox(
                          width: 76,
                          height: 70,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.memory(
                                  bytes,
                                  fit: BoxFit.cover,
                                  semanticLabel:
                                      'Selected post photo ${index + 1}',
                                ),
                              ),
                              Align(
                                alignment: AlignmentDirectional.topEnd,
                                child: IconButton(
                                  tooltip: 'Remove photo ${index + 1}',
                                  style: IconButton.styleFrom(
                                    backgroundColor: Colors.black54,
                                    foregroundColor: Colors.white,
                                  ),
                                  iconSize: 17,
                                  onPressed: _sending || _picking
                                      ? null
                                      : () => setState(() {
                                          _photos.removeAt(index);
                                          _attemptDraft = null;
                                          _photoError = null;
                                        }),
                                  icon: const Icon(Icons.close),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                Wrap(
                  spacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed:
                          _sending ||
                              _picking ||
                              _photos.length >= _communityPhotoLimit
                          ? null
                          : _pickPhotos,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: Text(
                        _picking ? 'Preparing photos…' : 'Add photos',
                      ),
                    ),
                    Text('${_photos.length} of $_communityPhotoLimit photos'),
                  ],
                ),
                if (_photoError case final error?) Text(error),
              ],
              const SizedBox(height: 10),
              BuyerPrimaryButton(
                label: _sending
                    ? 'Sending…'
                    : (editing
                          ? 'Save changes'
                          : (widget.reply ? 'Post reply' : 'Publish post')),
                onPressed: _canPublish ? _submit : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
