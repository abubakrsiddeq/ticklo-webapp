import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/section_header.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/presentation/events_providers.dart';
import 'package:ticklo/features/events/presentation/widgets/event_card.dart';
import 'package:ticklo/features/events/presentation/widgets/search_field_button.dart';
import 'package:ticklo/features/events/presentation/widgets/session_card.dart';
import 'package:ticklo/features/notifications/data/inbox_repository.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// Explore home (EVT-01): greeting, TickLO banner, event day and next ticket
/// shortcuts, then events in sections.
class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  bool _hideAnnouncement = false;

  Future<void> _refresh() async {
    ref
      ..invalidate(upcomingEventsProvider)
      ..invalidate(listedSessionsProvider)
      ..invalidate(announcementProvider);
    await ref.read(upcomingEventsProvider.future).catchError((_) => <EventSummary>[]);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    final events = ref.watch(upcomingEventsProvider);
    final sessions = ref.watch(listedSessionsProvider).value ?? const [];
    final announcement = ref.watch(announcementProvider).value;
    final scanEvents = ref.watch(scanEventsProvider).value ?? const [];
    final tickets = ref.watch(myTicketsProvider).value;
    final pendingActions = tickets?.pendingOrders.where((o) => o.isActive(DateTime.now())).length ?? 0;
    final now = DateTime.now();
    final nextGroup = tickets == null ? null : groupTickets(tickets.tickets, now).upcoming.firstOrNull;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Container(
                  color: context.colors.surfaceContainerLowest,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (profile?.university != null)
                                  Text(
                                    profile!.university!.labelWithCity,
                                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                  ),
                                Text(
                                  profile == null ? 'Assalam-o-Alaikum' : 'Assalam-o-Alaikum, ${profile.firstName}',
                                  style: context.text.headlineSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          _BellButton(
                            dot: pendingActions > 0 || ref.watch(inboxUnreadProvider) > 0,
                            onTap: () => context.push(AppRoutes.notifications),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SearchFieldButton(onTap: () => context.push(AppRoutes.search)),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(child: Divider(color: context.colors.outlineVariant.withValues(alpha: 0.6))),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                sliver: SliverList.list(
                  children: [
                    if (announcement != null && !_hideAnnouncement) ...[
                      InfoBanner(
                        icon: Icons.campaign_outlined,
                        title: 'TickLO update',
                        body: announcement.text,
                        tone: announcement.warning ? PillTone.warning : PillTone.info,
                        trailing: InkWell(
                          onTap: () => setState(() => _hideAnnouncement = true),
                          child: const Icon(Icons.close, size: 20),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (scanEvents.isNotEmpty) ...[
                      InfoBanner(
                        tone: PillTone.night,
                        icon: Icons.qr_code_scanner_rounded,
                        title: scanEvents.length == 1
                            ? 'You are on the gate team for ${scanEvents.first.name}'
                            : 'You are on the gate team for ${scanEvents.length} events',
                        body: 'Open Event day',
                        trailing: Icon(Icons.chevron_right, color: context.tokens.onNight),
                        onTap: () => context.push(AppRoutes.eventDay),
                      ),
                      const SizedBox(height: 20),
                    ],
                    if (nextGroup != null) ...[
                      SectionHeader(
                        'Your next event',
                        action: 'View pass',
                        onAction: () => context.push(AppRoutes.ticket(nextGroup.tickets.first.id)),
                      ),
                      _NextEventCard(group: nextGroup),
                      const SizedBox(height: 24),
                    ],
                    ...events.when(
                      loading: () => [
                        const Padding(
                          padding: EdgeInsets.all(48),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      ],
                      error: (_, _) => [
                        MessageView(
                          icon: Icons.wifi_off_rounded,
                          title: 'Could not load events',
                          body: 'Check your internet connection and try again.',
                          action: FilledButton(
                            onPressed: () => ref.invalidate(upcomingEventsProvider),
                            child: const Text('Try again'),
                          ),
                        ),
                      ],
                      data: (list) => _sections(context, list, sessions, profile?.university?.id),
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

  List<Widget> _sections(BuildContext context, List<EventSummary> all, List<SessionSummary> sessions, String? uniId) {
    if (all.isEmpty && sessions.isEmpty) {
      return const [
        MessageView(
          icon: Icons.event_busy_outlined,
          title: 'No upcoming events yet',
          body: 'Societies are setting up their next events. Check back soon.',
        ),
      ];
    }
    final now = DateTime.now();
    final live = all.where((e) => !e.isCancelled).toList();
    final week = live.where((e) => e.startsAt.isBefore(now.add(const Duration(days: 7)))).take(5).toList();
    final shown = <String>{...week.map((e) => e.id)};
    final atUni = uniId == null
        ? <EventSummary>[]
        : live.where((e) => e.society.university?.id == uniId && !shown.contains(e.id)).take(4).toList();
    shown.addAll(atUni.map((e) => e.id));
    final festivals = live.where((e) => e.isFestival && !shown.contains(e.id)).take(3).toList();
    shown.addAll(festivals.map((e) => e.id));
    final competitions = live.where((e) => e.isCompetition && !shown.contains(e.id)).take(4).toList();
    shown.addAll(competitions.map((e) => e.id));
    final rest = all.where((e) => !shown.contains(e.id)).toList();
    final remaining = ref.watch(remainingProvider(week.map((e) => e.id).join(','))).value;

    Widget gap() => const SizedBox(height: 12);
    return [
      if (week.isNotEmpty) ...[
        SectionHeader('This week', action: 'See all', onAction: () => context.push(AppRoutes.search)),
        for (final (i, e) in week.indexed) ...[
          Appear(
            index: i,
            child: EventCard(event: e, remaining: remaining?[e.id]),
          ),
          gap(),
        ],
        const SizedBox(height: 16),
      ],
      if (atUni.isNotEmpty) ...[
        const SectionHeader('At your university'),
        for (final (i, e) in atUni.indexed) ...[
          Appear(
            index: i,
            child: EventRowCard(event: e),
          ),
          gap(),
        ],
        const SizedBox(height: 16),
      ],
      if (festivals.isNotEmpty) ...[
        const SectionHeader('Festivals'),
        for (final (i, e) in festivals.indexed) ...[
          Appear(
            index: i,
            child: EventCard(event: e),
          ),
          gap(),
        ],
        const SizedBox(height: 16),
      ],
      if (competitions.isNotEmpty) ...[
        const SectionHeader('Competitions open for registration'),
        for (final (i, e) in competitions.indexed) ...[
          Appear(
            index: i,
            child: EventRowCard(event: e),
          ),
          gap(),
        ],
        const SizedBox(height: 16),
      ],
      if (sessions.isNotEmpty) ...[
        const SectionHeader('Inside festivals'),
        for (final (i, s) in sessions.take(6).indexed) ...[
          Appear(
            index: i,
            child: SessionCard(session: s),
          ),
          gap(),
        ],
        const SizedBox(height: 16),
      ],
      if (rest.isNotEmpty) ...[
        const SectionHeader('All upcoming'),
        for (final (i, e) in rest.indexed) ...[
          Appear(
            index: i,
            child: EventRowCard(event: e),
          ),
          gap(),
        ],
      ],
    ];
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.dot, required this.onTap});
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Material(
        color: context.tokens.card,
        shape: CircleBorder(side: BorderSide(color: context.colors.outlineVariant)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: const SizedBox(width: 44, height: 44, child: Icon(Icons.notifications_none_rounded)),
        ),
      ),
      if (dot)
        Positioned(
          right: 9,
          top: 9,
          child: Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: context.tokens.success,
              shape: BoxShape.circle,
              border: Border.all(color: context.tokens.card, width: 2),
            ),
          ),
        ),
    ],
  );
}

class _NextEventCard extends StatelessWidget {
  const _NextEventCard({required this.group});
  final TicketGroup group;

  @override
  Widget build(BuildContext context) {
    final e = group.event;
    return TCard(
      onTap: () => context.push(AppRoutes.ticket(group.tickets.first.id)),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: context.tokens.successContainer, borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.qr_code_2_rounded, color: context.colors.onSurface),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.name, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(
                  [
                    formatRelativeDay(e.startsAt, DateTime.now()),
                    if (e.venue?.isNotEmpty == true) e.venue!,
                  ].join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Pill('Ready offline', tone: PillTone.success, dense: true),
        ],
      ),
    );
  }
}
