import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../app/routes/app_routes.dart';
import '../../app/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../widgets/motion.dart';
import 'push_service.dart';

/// The signed-in user's notification inbox, live.
///
/// While the app is open, every new notification (a payment request, a
/// payment to confirm, a reminder...) slides in as a banner at the top. This
/// works on every platform, including before push is set up; when the app is
/// in the background the phone's own notification is shown by FCM instead.
class InboxService extends GetxService {
  final NotificationRepo _repo = Get.find();

  final items = <AppNotification>[].obs;
  final unread = 0.obs;

  String? _uid;
  StreamSubscription<List<AppNotification>>? _sub;
  final Set<String> _seen = {};
  bool _primed = false;
  DateTime _since = DateTime.now();

  void start(String uid) {
    if (_uid == uid) return;
    stop();
    _uid = uid;
    _primed = false;
    _since = DateTime.now().subtract(const Duration(seconds: 5));
    _sub = _repo.inbox(uid).listen(_onItems, onError: (_) {});
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    _uid = null;
    _seen.clear();
    items.clear();
    unread.value = 0;
  }

  void _onItems(List<AppNotification> list) {
    items.assignAll(list);
    unread.value = list.where((n) => !n.read).length;
    final fresh = <AppNotification>[];
    for (final n in list) {
      if (_seen.add(n.id) && _primed && !n.read && (n.createdAt == null || n.createdAt!.isAfter(_since))) {
        fresh.add(n);
      }
    }
    // The first snapshot is history, not news.
    _primed = true;
    if (fresh.isEmpty) return;
    final n = fresh.first;
    // Already looking at that bill: just mark it read.
    if (n.splitId != null && Get.currentRoute == Routes.split(n.roomId ?? '', n.splitId!)) {
      markRead(n);
      return;
    }
    _Banner.show(n, more: fresh.length - 1, onTap: () => open(n));
  }

  void markRead(AppNotification n) {
    final uid = _uid;
    if (uid != null && !n.read) _repo.markRead(uid, n.id).catchError((_) {});
  }

  /// Marks every unread notification about a bill as read (when it is opened).
  void markReadForSplit(String splitId) {
    for (final n in items.where((n) => n.splitId == splitId && !n.read)) {
      markRead(n);
    }
  }

  void open(AppNotification n) {
    markRead(n);
    if (n.type == 'invite') {
      Get.until((r) => r.settings.name == Routes.home || r.isFirst);
    } else if (n.roomId == null) {
      Get.toNamed(Routes.notifications);
    } else {
      PushService.openTarget(roomId: n.roomId, splitId: n.splitId);
    }
  }
}

/// A notification banner that slides down from the top, then leaves on its own.
class _Banner extends StatefulWidget {
  const _Banner({required this.n, required this.more, required this.onTap, required this.onDone});
  final AppNotification n;
  final int more;
  final VoidCallback onTap;
  final VoidCallback onDone;

  static OverlayEntry? _current;

  static void show(AppNotification n, {required int more, required VoidCallback onTap}) {
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;
    _current?.remove();
    late OverlayEntry entry;
    void done() {
      if (_current == entry) _current = null;
      if (entry.mounted) entry.remove();
    }

    entry = OverlayEntry(
      builder: (_) => _Banner(n: n, more: more, onTap: onTap, onDone: done),
    );
    _current = entry;
    overlay.insert(entry);
    HapticFeedback.lightImpact();
  }

  @override
  State<_Banner> createState() => _BannerState();
}

class _BannerState extends State<_Banner> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    reverseDuration: const Duration(milliseconds: 260),
  )..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 5), _dismiss);
  }

  Future<void> _dismiss() async {
    _timer?.cancel();
    if (!mounted) return;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  (IconData, Color, Color) _style(BuildContext context) {
    final c = StatusColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    return switch (widget.n.type) {
      'share_confirmed' ||
      'share_paid_direct' ||
      'split_settled' ||
      'settled_up' ||
      'join_approved' => (Icons.check_rounded, c.owed, c.owedContainer),
      'share_marked' || 'join_request' || 'reminder' => (Icons.hourglass_top_rounded, c.pending, c.pendingContainer),
      'share_rejected' || 'overdue' || 'removed' => (Icons.error_outline_rounded, c.owe, c.oweContainer),
      'comment' => (Icons.chat_bubble_outline_rounded, scheme.onPrimaryContainer, scheme.primaryContainer),
      _ => (Icons.request_quote_rounded, scheme.onPrimaryContainer, scheme.primaryContainer),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, color, bg) = _style(context);
    final still = reduceMotion(context);
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic);
    final card = Material(
      color: theme.colorScheme.surfaceContainerLowest,
      elevation: 10,
      shadowColor: Colors.black.withValues(alpha: 0.25),
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () {
          _dismiss();
          widget.onTap();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: bg,
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.n.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                    if (widget.more > 0)
                      Text(
                        '+${widget.more} more',
                        style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Dismiss',
                visualDensity: VisualDensity.compact,
                onPressed: _dismiss,
                icon: const Icon(Icons.close_rounded, size: 18),
              ),
            ],
          ),
        ),
      ),
    );
    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Semantics(
                liveRegion: true,
                button: true,
                label: '${widget.n.title}. ${widget.n.body}',
                hint: 'Opens it',
                child: Dismissible(
                  key: ValueKey(widget.n.id),
                  direction: DismissDirection.up,
                  onDismissed: (_) => widget.onDone(),
                  child: still
                      ? FadeTransition(opacity: _c, child: card)
                      : SlideTransition(
                          position: Tween(begin: const Offset(0, -1.3), end: Offset.zero).animate(curve),
                          child: FadeTransition(opacity: _c, child: card),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
