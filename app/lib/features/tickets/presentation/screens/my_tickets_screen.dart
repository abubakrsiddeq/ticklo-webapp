import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/offline_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/booking/data/teams_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/team_entry.dart';
import 'package:ticklo/features/booking/presentation/widgets/hold_timer.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:ticklo/features/tickets/presentation/widgets/pending_order_tile.dart';
import 'package:ticklo/features/tickets/presentation/widgets/ticket_group_card.dart';

/// TKT-01 My tickets: Upcoming, In progress, Waitlists, Competitions, Past.
/// Tickets open from the copy saved on the phone (works offline).
class MyTicketsScreen extends ConsumerStatefulWidget {
  const MyTicketsScreen({super.key});

  @override
  ConsumerState<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends ConsumerState<MyTicketsScreen> {
  int? _tab;

  Future<void> _refresh() async {
    ref
      ..invalidate(myWaitlistProvider)
      ..invalidate(myTeamsProvider);
    await ref.read(myTicketsProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return Scaffold(
        body: SafeArea(
          child: MessageView(
            icon: Icons.confirmation_number_outlined,
            title: 'Log in to see your tickets',
            body: 'Your tickets and their QR codes show here, also without internet.',
            action: FilledButton(
              onPressed: () => context.push(AppRoutes.loginNext(AppRoutes.tickets)),
              child: const Text('Log in'),
            ),
          ),
        ),
      );
    }

    final tickets = ref.watch(myTicketsProvider);
    final waitlist = ref.watch(myWaitlistProvider).value ?? const [];
    final teams = ref.watch(myTeamsProvider).value ?? const [];
    final data = tickets.value;
    final now = DateTime.now();
    final grouped = data == null ? null : groupTickets(data.tickets, now);
    final pending = data?.pendingOrders.where((o) => o.isActive(now)).toList() ?? const [];
    final activeTeams = teams.where((t) => t.status != 'withdrawn').toList();
    final needAction =
        pending.where((o) => o.effectiveStatus(now) != 'under_review').length +
        waitlist.where((w) => w.isOffered).length +
        activeTeams.where((t) => t.stage(now) == 'pay_now').length;

    final tabs = [
      ChipTab('Upcoming (${grouped?.upcoming.length ?? 0})'),
      ChipTab('In progress', badge: pending.length),
      ChipTab('Waitlists', badge: waitlist.where((w) => w.isOffered).length),
      ChipTab('Competitions', badge: activeTeams.where((t) => t.stage(now) == 'pay_now').length),
      const ChipTab('Past'),
    ];
    final tab = _tab ?? (grouped != null && grouped.upcoming.isEmpty && pending.isNotEmpty ? 1 : 0);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              color: context.colors.surfaceContainerLowest,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(child: Text('My tickets', style: context.text.headlineMedium)),
                      if (needAction > 0) Pill('$needAction need action', tone: PillTone.danger, icon: Icons.circle),
                    ],
                  ),
                  if (data?.isOffline ?? false) ...[
                    const SizedBox(height: 10),
                    OfflineBanner(message: 'No internet. Saved on this phone (updated ${_ago(data!.updatedAt)}).'),
                  ],
                ],
              ),
            ),
            Container(
              color: context.colors.surfaceContainerLowest,
              padding: const EdgeInsets.only(bottom: 12),
              child: ChipTabs(tabs: tabs, selected: tab, onChanged: (i) => setState(() => _tab = i)),
            ),
            const Divider(),
            Expanded(
              child: switch (tickets) {
                AsyncData(:final value) => RefreshIndicator(
                  onRefresh: _refresh,
                  child: switch (tab) {
                    0 => _groups(value, grouped!.upcoming, past: false),
                    1 => _pending(pending),
                    2 => _waitlists(waitlist),
                    3 => _teams(activeTeams),
                    _ => _groups(value, grouped!.past, past: true),
                  },
                ),
                AsyncError() => MessageView(
                  icon: Icons.wifi_off_outlined,
                  title: 'Could not load your tickets',
                  body: 'Connect to the internet once. After that your tickets also open without internet.',
                  action: FilledButton(
                    onPressed: () => ref.invalidate(myTicketsProvider),
                    child: const Text('Try again'),
                  ),
                ),
                _ => const SingleChildScrollView(padding: EdgeInsets.all(20), child: SkeletonList(count: 3)),
              },
            ),
          ],
        ),
      ),
    );
  }

  String _ago(DateTime t) {
    final m = DateTime.now().difference(t).inMinutes;
    if (m < 1) return 'just now';
    if (m < 60) return '$m min ago';
    if (m < 60 * 24) return '${m ~/ 60} h ago';
    return formatShortDateTime(t);
  }

  /// Scrollable even when empty, so pull to refresh works.
  Widget _empty({required IconData icon, required String title, required String body, Widget? action}) => ListView(
    children: [
      SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.55,
        child: MessageView(icon: icon, title: title, body: body, action: action),
      ),
    ],
  );

  Widget _groups(MyTickets data, List<TicketGroup> groups, {required bool past}) {
    if (groups.isEmpty) {
      return _empty(
        icon: Icons.confirmation_number_outlined,
        title: past ? 'No past tickets' : 'No tickets yet',
        body: past
            ? 'Events you went to show here.'
            : 'Events you book on TickLO will live here and work even when you have no internet at the gate.',
        action: past
            ? null
            : FilledButton.icon(
                onPressed: () => context.go(AppRoutes.events),
                icon: const Icon(Icons.explore_outlined),
                label: const Text('Explore events'),
              ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, i) => Appear(
        index: i,
        child: TicketGroupCard(group: groups[i], past: past),
      ),
    );
  }

  Widget _pending(List<PendingOrder> pending) {
    if (pending.isEmpty) {
      return _empty(
        icon: Icons.hourglass_empty_rounded,
        title: 'Nothing in progress',
        body: 'Bookings waiting for payment or for the society to check show here.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        for (final o in pending) ...[PendingOrderTile(order: o), const SizedBox(height: 12)],
        Text(
          'Keep the reference code in your transfer remarks so the society matches it fast.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _waitlists(List<WaitlistEntry> list) {
    if (list.isEmpty) {
      return _empty(
        icon: Icons.hourglass_top_rounded,
        title: 'No waitlists',
        body: 'Join the waitlist of a sold-out ticket and we tell you when one opens up for you.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        for (final w in list) ...[
          TCard(
            borderColor: w.isOffered ? context.colors.primary : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(w.eventName, style: context.text.titleMedium)),
                    if (w.isOffered)
                      Ticking(
                        until: w.offerExpiresAt!,
                        onExpired: () => ref.invalidate(myWaitlistProvider),
                        builder: (context, left) =>
                            Pill('Held · ${left.inMinutes} min', tone: PillTone.success, dense: true),
                      )
                    else
                      Pill('#${w.position} in line', tone: PillTone.info, dense: true),
                  ],
                ),
                Text(w.targetName, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (w.isOffered)
                      Expanded(
                        child: FilledButton(
                          onPressed: () async {
                            final id = w.orgSlug == null || w.eventSlug == null
                                ? null
                                : await ref.read(eventPageRepositoryProvider).eventIdOf(w.orgSlug!, w.eventSlug!);
                            if (id == null || !mounted) return;
                            if (!context.mounted) return;
                            await context.push(
                              w.sessionId != null
                                  ? AppRoutes.registerTeam(id, w.sessionId!)
                                  : AppRoutes.book(id, ticketTypeId: w.ticketTypeId),
                            );
                          },
                          child: Text(w.sessionId != null ? 'Register now' : 'Book now'),
                        ),
                      )
                    else
                      const Spacer(),
                    TextButton(
                      onPressed: () async {
                        await ref.read(eventPageRepositoryProvider).leaveWaitlist(w.id).catchError((_) {});
                        ref.invalidate(myWaitlistProvider);
                      },
                      child: const Text('Leave'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget _teams(List<TeamEntry> teams) {
    if (teams.isEmpty) {
      return _empty(
        icon: Icons.emoji_events_outlined,
        title: 'No competitions yet',
        body: 'Teams you register or apply with show here, with their status and payment.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        for (final t in teams) ...[_TeamCard(entry: t), const SizedBox(height: 12)],
      ],
    );
  }
}

class _TeamCard extends ConsumerStatefulWidget {
  const _TeamCard({required this.entry});
  final TeamEntry entry;

  @override
  ConsumerState<_TeamCard> createState() => _TeamCardState();
}

class _TeamCardState extends ConsumerState<_TeamCard> {
  bool _busy = false;

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final res = await ref.read(teamsRepositoryProvider).pay(widget.entry.id);
      ref.invalidate(myTeamsProvider);
      if (res.orderId != null && mounted) await context.push(AppRoutes.order(res.orderId!));
    } on BookingFailure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.websiteOutdated ? 'Paying in the app is not ready yet. Use the TickLO website.' : e.message,
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final now = DateTime.now();
    final stage = e.stage(now);
    final (label, tone) = switch (stage) {
      'paid' => ('Paid', PillTone.success),
      'pay_now' => ('Accepted', PillTone.success),
      'paying' => ('Awaiting payment', PillTone.warning),
      'in_review' => ('Review mein hai', PillTone.warning),
      'declined' => ('Declined', PillTone.danger),
      'withdrawn' => ('Withdrawn', PillTone.neutral),
      _ => ('Applied', PillTone.info),
    };
    return TCard(
      borderColor: stage == 'pay_now' ? context.colors.primary : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Pill(label, tone: tone, dense: true),
              const Spacer(),
              Text(formatShortDateTime(e.sessionStartsAt), style: context.text.labelSmall),
            ],
          ),
          const SizedBox(height: 6),
          Text('${e.eventName} · ${e.teamName}', style: context.text.titleMedium),
          Text(
            '${e.sessionName} · ${e.memberCount} member${e.memberCount == 1 ? '' : 's'}',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          if (stage == 'declined' && e.rejectReason != null) ...[
            const SizedBox(height: 6),
            Text('Reason: ${e.rejectReason}', style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ],
          if (stage == 'applied')
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'The society is reviewing your team. If you are accepted, pay within 48 hours.',
                style: context.text.bodySmall,
              ),
            ),
          if (stage == 'pay_now') ...[
            const SizedBox(height: 8),
            if (e.payBy != null)
              Ticking(
                until: e.payBy!,
                builder: (context, left) => Text(
                  left.isNegative
                      ? 'Pay now: your place may go to the next team.'
                      : 'Pay within ${left.inHours} h ${left.inMinutes % 60} min to keep your place.',
                  style: context.text.labelMedium?.copyWith(color: context.tokens.warning),
                ),
              ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _busy ? null : _pay, child: Text('Pay now · ${formatPkr(e.totalFee)}')),
          ],
          if ((stage == 'paying' || stage == 'in_review') && e.orderId != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => context.push(AppRoutes.order(e.orderId!)),
              child: const Text('Open payment'),
            ),
          ],
          if (e.canChange(now))
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => context.push(AppRoutes.changeTeam(e.id)),
                child: const Text('Change members or withdraw'),
              ),
            ),
        ],
      ),
    );
  }
}
