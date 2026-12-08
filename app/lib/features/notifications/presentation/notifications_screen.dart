import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/history_repository.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/notifications/data/inbox_repository.dart';
import 'package:ticklo/features/notifications/domain/inbox.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// NOT-01 Notifications inbox (design 120, D-142): what changed for my
/// tickets, my societies and (for admins) the TickLO team, newest first, with
/// the things to do now on top.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  InboxGroup? _group;

  Future<void> _refresh() async {
    ref
      ..invalidate(myTicketsProvider)
      ..invalidate(myHistoryProvider)
      ..invalidate(myWaitlistProvider)
      ..invalidate(myInvitesProvider)
      ..invalidate(myTransfersProvider)
      ..invalidate(myOrgsProvider)
      ..invalidate(inboxProvider);
    await ref.read(inboxProvider.future).catchError((_) => const <InboxItem>[]);
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = ref.watch(currentUserProvider.select((u) => u != null));
    final async = ref.watch(inboxProvider);
    final read = ref.watch(inboxReadProvider);
    final items = async.value ?? const <InboxItem>[];
    final unread = read.unread(items);
    return Scaffold(
      appBar: TAppBar(
        title: 'Notifications',
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: unread == 0 ? null : () => ref.read(inboxReadProvider.notifier).markAllRead(items),
              child: const Text('Mark all read'),
            ),
        ],
      ),
      body: !loggedIn
          ? MessageView(
              icon: Icons.notifications_none_rounded,
              title: 'Log in to see your notifications',
              body: 'Ticket updates, payment decisions and event alerts show up here.',
              action: FilledButton(
                onPressed: () => context.push(AppRoutes.loginNext(AppRoutes.notifications)),
                child: const Text('Log in'),
              ),
            )
          : async.hasError && !async.hasValue
          ? MessageView(
              icon: Icons.cloud_off_rounded,
              title: 'Could not load notifications',
              body: 'Check your connection and try again.',
              action: OutlinedButton(onPressed: _refresh, child: const Text('Retry')),
            )
          : !async.hasValue
          ? const SingleChildScrollView(
              padding: EdgeInsets.all(20),
              physics: NeverScrollableScrollPhysics(),
              child: SkeletonList(),
            )
          : _list(context, items, read),
    );
  }

  Widget _list(BuildContext context, List<InboxItem> items, InboxRead read) {
    final groups = [for (final g in InboxGroup.values) if (items.any((i) => i.group == g)) g];
    final shown = _group == null ? items : items.where((i) => i.group == _group).toList();
    final now = DateTime.now();
    final today = [for (final i in shown) if (i.live || samePktDay(i.at, now)) i];
    final earlier = [for (final i in shown) if (!i.live && !samePktDay(i.at, now)) i];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: items.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 60),
                MessageView(
                  icon: Icons.notifications_none_rounded,
                  title: 'No notifications yet',
                  body: 'Ticket updates and event alerts will show up here.',
                  action: OutlinedButton(onPressed: () => context.go(AppRoutes.events), child: const Text('Explore events')),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                if (groups.length > 1) ...[
                  const SizedBox(height: 8),
                  ChipTabs(
                    tabs: [
                      ChipTab('All', badge: read.unread(items)),
                      for (final g in groups) ChipTab(g.label, badge: read.unread([for (final i in items) if (i.group == g) i])),
                    ],
                    selected: _group == null ? 0 : groups.indexOf(_group!) + 1,
                    onChanged: (i) => setState(() => _group = i == 0 ? null : groups[i - 1]),
                  ),
                ],
                if (today.isNotEmpty) ...[
                  const _Heading('Today'),
                  for (final i in today) InboxTile(item: i, unread: read.isUnread(i), now: now),
                ],
                if (earlier.isNotEmpty) ...[
                  const _Heading('Earlier'),
                  for (final i in earlier) InboxTile(item: i, unread: read.isUnread(i), now: now),
                ],
              ],
            ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
    child: Text(
      text.toUpperCase(),
      style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant, letterSpacing: 0.8),
    ),
  );
}

/// One inbox line: icon, title, time and what to do.
class InboxTile extends StatelessWidget {
  const InboxTile({super.key, required this.item, required this.unread, required this.now});
  final InboxItem item;
  final bool unread;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (icon, fg, bg) = switch (item.kind) {
      InboxKind.hold => (Icons.timer_outlined, t.warning, t.warningContainer),
      InboxKind.approved => (Icons.check_circle_outline, t.success, t.successContainer),
      InboxKind.rejected => (Icons.error_outline, t.danger, t.dangerContainer),
      InboxKind.decision => (Icons.history_rounded, t.info, t.infoContainer),
      InboxKind.waitlist => (Icons.bolt_rounded, t.success, t.successContainer),
      InboxKind.eventSoon => (Icons.event_outlined, t.info, t.infoContainer),
      InboxKind.invite => (Icons.group_add_outlined, t.info, t.infoContainer),
      InboxKind.payments => (Icons.receipt_long_outlined, t.warning, t.warningContainer),
      InboxKind.sentBack => (Icons.edit_note_rounded, t.danger, t.dangerContainer),
      InboxKind.adminReview => (Icons.admin_panel_settings_outlined, t.night, context.colors.secondaryContainer),
      InboxKind.adminDisputes => (Icons.gpp_maybe_outlined, t.danger, t.dangerContainer),
    };
    final link = item.link;
    return Material(
      color: unread ? context.colors.primary.withValues(alpha: 0.05) : Colors.transparent,
      child: InkWell(
        onTap: link == null ? null : () => item.go ? context.go(link) : context.push(link),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(icon, size: 20, color: fg),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: context.text.titleSmall?.copyWith(fontWeight: unread ? FontWeight.w700 : null),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          item.live ? 'now' : shortAgo(item.at, now),
                          style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                        if (unread) ...[
                          const SizedBox(width: 6),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: context.colors.primary, shape: BoxShape.circle),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.body,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
