import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/calendar.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/section_header.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/auth/presentation/widgets/login_sheet.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';
import 'package:ticklo/features/events/presentation/session_actions.dart';
import 'package:ticklo/features/events/presentation/widgets/ambassador_apply_sheet.dart';
import 'package:ticklo/features/events/presentation/widgets/confidence_box.dart';
import 'package:ticklo/features/events/presentation/widgets/event_card.dart';
import 'package:ticklo/features/events/presentation/widgets/poster_hero.dart';
import 'package:ticklo/features/events/presentation/widgets/results_card.dart';
import 'package:ticklo/features/events/presentation/widgets/session_tile.dart';
import 'package:ticklo/features/events/presentation/widgets/share_sheet.dart';
import 'package:ticklo/features/events/presentation/widgets/ticket_type_card.dart';
import 'package:url_launcher/url_launcher.dart';

/// EVT-03 event page: poster, society, when and where, tickets, festival
/// schedule and competitions, waitlist and the ambassador program.
class EventDetailsScreen extends ConsumerWidget {
  const EventDetailsScreen({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(eventPageProvider(eventId));
    return page.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, _) => Scaffold(
        appBar: const _BarePlainBar(),
        body: MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load this event',
          body: 'Check your internet connection and try again.',
          action: FilledButton(
            onPressed: () => ref.invalidate(eventPageProvider(eventId)),
            child: const Text('Try again'),
          ),
        ),
      ),
      data: (p) => p == null
          ? const Scaffold(
              appBar: _BarePlainBar(),
              body: MessageView(
                icon: Icons.search_off_rounded,
                title: 'Event not found',
                body: 'It may be private or removed.',
              ),
            )
          : _EventView(page: p),
    );
  }
}

class _BarePlainBar extends StatelessWidget implements PreferredSizeWidget {
  const _BarePlainBar();
  @override
  Size get preferredSize => const Size.fromHeight(56);
  @override
  Widget build(BuildContext context) => AppBar();
}

class _EventView extends ConsumerWidget {
  const _EventView({required this.page});
  final EventPage page;

  String get _webUrl => Env.site(page.event.webPath).toString();

  void _book(BuildContext context, WidgetRef ref, {String? ticketTypeId}) {
    final target = AppRoutes.book(page.event.id, ticketTypeId: ticketTypeId);
    if (ref.read(currentUserProvider) == null) {
      showLoginSheet(
        context,
        title: 'Log in to book ${page.event.name}',
        body: 'You will come right back here to finish your booking.',
        next: target,
      );
      return;
    }
    context.push(target);
  }

  Future<void> _joinWaitlist(BuildContext context, WidgetRef ref, EventTicketType t) async {
    if (ref.read(currentUserProvider) == null) {
      await showLoginSheet(context, title: 'Log in to join the waitlist', next: AppRoutes.eventDetails(page.event.id));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(eventPageRepositoryProvider).joinWaitlist(ticketTypeId: t.id);
      messenger.showSnackBar(
        const SnackBar(content: Text('You are on the waitlist. We will tell you when a ticket opens up for you.')),
      );
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(friendlyDbError(e, fallback: 'Could not join the waitlist.'))));
    }
    ref.invalidate(eventPageProvider(page.event.id));
  }

  Future<void> _leaveWaitlist(BuildContext context, WidgetRef ref, WaitlistEntry w) async {
    await ref.read(eventPageRepositoryProvider).leaveWaitlist(w.id).catchError((_) {});
    ref.invalidate(eventPageProvider(page.event.id));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = page.event;
    final now = DateTime.now();
    final onSale = page.onSale(now);
    final from = page.fromPrice(now);
    final ambassador = page.ambassador;

    final groups = _ticketGroups();
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(eventPageProvider(e.id)),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: PosterHero(
                url: e.posterUrl,
                name: e.name,
                heroTag: 'poster-${e.id}',
                top: Row(
                  children: [
                    CircleIconButton(
                      icon: Icons.arrow_back,
                      tooltip: 'Back',
                      onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.events),
                    ),
                    const Spacer(),
                    CircleIconButton(
                      icon: Icons.ios_share_rounded,
                      tooltip: 'Share',
                      onPressed: () => showShareSheet(
                        context,
                        title: e.name,
                        url: _webUrl,
                        message:
                            '${e.name} by ${e.society.name}${from == null ? '' : ' · Tickets from ${formatPkr(from)}'}',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
              sliver: SliverList.list(
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Pill(formatBadge(e), tone: PillTone.outline),
                      if (e.society.university != null)
                        Pill(e.society.university!.labelWithCity, tone: PillTone.success),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(e.name, style: context.text.displaySmall),
                  const SizedBox(height: 16),
                  ..._statusBanner(context, now),
                  TCard(
                    onTap: () => context.push(AppRoutes.society(e.society.slug)),
                    child: Row(
                      children: [
                        Avatar(name: e.society.name, url: e.society.logoUrl, size: 46, square: true),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      e.society.name,
                                      style: context.text.titleMedium,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(Icons.verified_rounded, size: 18, color: context.colors.primary),
                                ],
                              ),
                              Text(
                                'View society profile & events',
                                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TCard(
                    child: Column(
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.calendar_today_outlined, color: context.colors.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(formatDate(e.startsAt), style: context.text.titleMedium),
                                  Text(
                                    formatEventRange(e.startsAt, e.endsAt).split(' · ').last,
                                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            if (e.endsAt.isAfter(now) && !e.isCancelled)
                              InkWell(
                                borderRadius: BorderRadius.circular(99),
                                onTap: () => launchUrl(
                                  googleCalendarUrl(
                                    name: e.name,
                                    startsAt: e.startsAt,
                                    endsAt: e.endsAt,
                                    venue: e.venue ?? '',
                                    url: _webUrl,
                                    details: page.description,
                                  ),
                                  mode: LaunchMode.externalApplication,
                                ),
                                child: const Pill('Add to calendar', tone: PillTone.success),
                              ),
                          ],
                        ),
                        if (e.venue?.isNotEmpty == true) ...[
                          const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
                          Row(
                            children: [
                              Icon(Icons.location_on_outlined, color: context.colors.primary),
                              const SizedBox(width: 12),
                              Expanded(child: Text(e.venue!, style: context.text.titleMedium)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const ConfidenceBox(),
                  if (page.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 24),
                    Text('About', style: context.text.headlineSmall),
                    const SizedBox(height: 8),
                    _ExpandableText(text: page.description!.trim()),
                  ],
                  if (page.hasSessions) ..._festivalSections(context, now),
                  if (page.ticketTypes.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    Text(e.isFestival ? 'Passes and tickets' : 'Tickets', style: context.text.headlineSmall),
                    const SizedBox(height: 12),
                    for (final (title, types) in groups) ...[
                      if (title != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4, bottom: 8),
                          child: Text(
                            title,
                            style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ),
                      for (final t in types) ...[
                        TicketTypeCard(
                          page: page,
                          type: t,
                          onWaitlist: () => _joinWaitlist(context, ref, t),
                          onLeaveWaitlist: (w) => _leaveWaitlist(context, ref, w),
                          onBookOffer: () => _book(context, ref, ticketTypeId: t.id),
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                  if (ambassador != null && (ambassador.applicationsOpen || ambassador.myStatus != null)) ...[
                    const SizedBox(height: 14),
                    _AmbassadorCard(
                      page: page,
                      onApply: () async {
                        if (ref.read(currentUserProvider) == null) {
                          await showLoginSheet(
                            context,
                            title: 'Log in to become an ambassador',
                            next: AppRoutes.eventDetails(e.id),
                          );
                          return;
                        }
                        final sent = await showAmbassadorApplySheet(context, eventId: e.id, info: ambassador);
                        if (sent == true && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Application sent. The society will let you know.')),
                          );
                          ref.invalidate(eventPageProvider(e.id));
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: page.ticketTypes.isEmpty && page.hasSessions
          ? null
          : BottomActionBar(
              leading: from == null
                  ? null
                  : PriceSummary(
                      caption: 'From',
                      value: formatPkr(from, freeLabel: 'Free'),
                    ),
              child: FilledButton(
                onPressed: onSale ? () => _book(context, ref) : null,
                child: Text(onSale ? 'Get tickets' : _closedLabel(now)),
              ),
            ),
    );
  }

  String _closedLabel(DateTime now) {
    final e = page.event;
    if (e.isCancelled) return 'Event cancelled';
    if (!e.endsAt.isAfter(now)) return 'Event ended';
    if (page.paused) return 'Sales paused';
    if (page.ticketTypes.isNotEmpty && page.ticketTypes.every((t) => t.soldOut)) return 'Sold out';
    if (page.ticketTypes.any((t) => page.saleOf(t, now) == TicketSale.notStarted)) return 'Sale not started';
    return 'Sale closed';
  }

  List<Widget> _statusBanner(BuildContext context, DateTime now) {
    final e = page.event;
    Widget gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);
    if (e.isCancelled) {
      return [
        gap(
          const InfoBanner(
            tone: PillTone.danger,
            icon: Icons.cancel_outlined,
            title: 'Event cancelled',
            body: 'Ticket sales are closed. The society contacts everyone who paid about refunds.',
          ),
        ),
      ];
    }
    if (!e.endsAt.isAfter(now)) {
      return [
        gap(
          InfoBanner(
            tone: PillTone.neutral,
            icon: Icons.event_available_outlined,
            title: 'Ended',
            body: '${e.name} took place on ${formatDate(e.startsAt)}. See upcoming events from ${e.society.name}.',
          ),
        ),
      ];
    }
    if (page.paused) {
      return [
        gap(
          const InfoBanner(
            tone: PillTone.warning,
            icon: Icons.pause_circle_outline,
            title: 'Ticket sales are paused',
            body: 'Tickets already bought still work.',
          ),
        ),
      ];
    }
    final notStarted = page.ticketTypes.where((t) => page.saleOf(t, now) == TicketSale.notStarted).toList();
    if (!page.onSale(now) && notStarted.isNotEmpty) {
      final opens = notStarted.map((t) => t.saleStartsAt!).reduce((a, b) => a.isBefore(b) ? a : b);
      return [
        gap(
          InfoBanner(
            icon: Icons.schedule_rounded,
            title: 'Sale not started yet',
            body: 'Tickets go live on ${formatDay(opens)} at ${formatTime(opens)} PKT.',
          ),
        ),
      ];
    }
    return const [];
  }

  /// Festival tickets grouped like the web: passes, tickets for one session, entry.
  List<(String?, List<EventTicketType>)> _ticketGroups() {
    if (!page.hasSessions) return [(null, page.ticketTypes)];
    final passes = page.ticketTypes.where((t) => t.allSessions).toList();
    final single = page.ticketTypes.where((t) => !t.allSessions && t.sessionIds.isNotEmpty).toList();
    final entry = page.ticketTypes.where((t) => !t.allSessions && t.sessionIds.isEmpty).toList();
    return [
      if (passes.isNotEmpty) ('🎟️ Festival passes', passes),
      if (single.isNotEmpty) ('Tickets for one session', single),
      if (entry.isNotEmpty) ('🚪 Entry tickets', entry),
    ];
  }

  List<Widget> _festivalSections(BuildContext context, DateTime now) {
    final e = page.event;
    final upcoming = page.sessions.where((s) => !s.isCompetition && s.endsAt.isAfter(now)).take(3).toList();
    final competitions = page.competitions;
    final results = page.sessions.where((s) => s.results.isNotEmpty).toList();
    return [
      if (results.isNotEmpty) ...[
        const SizedBox(height: 24),
        for (final s in results) ...[ResultsCard(session: s), const SizedBox(height: 10)],
      ],
      if (page.sessions.any((s) => !s.isCompetition)) ...[
        const SizedBox(height: 24),
        SectionHeader('Schedule', action: 'Full schedule', onAction: () => context.push(AppRoutes.schedule(e.id))),
        for (final s in upcoming.isEmpty ? page.sessions.where((s) => !s.isCompetition).take(3) : upcoming) ...[
          Builder(
            builder: (context) {
              final a = sessionAction(page, s, now);
              return SessionTile(
                session: s,
                action: a.label,
                actionEnabled: a.enabled,
                onTap: () => context.push(sessionRoute(e.id, s)),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
      if (competitions.isNotEmpty) ...[
        const SizedBox(height: 18),
        const SectionHeader('Compete'),
        for (final s in competitions) ...[
          Builder(
            builder: (context) {
              final a = sessionAction(page, s, now);
              return SessionTile(
                session: s,
                action: a.label,
                actionEnabled: a.enabled,
                onTap: () => context.push(sessionRoute(e.id, s)),
              );
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    ];
  }
}

class _AmbassadorCard extends StatelessWidget {
  const _AmbassadorCard({required this.page, required this.onApply});
  final EventPage page;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final info = page.ambassador!;
    final (title, body, canApply) = switch (info.myStatus) {
      'ambassador' || 'approved' => ('You are an ambassador', 'Share your link from your ambassador page.', false),
      'pending' => ('Application sent', 'The society will accept or decline it soon.', false),
      'rejected' => ('Application not accepted', 'The society did not accept your application this time.', false),
      _ => ('Become an ambassador', info.rewardLine ?? 'Bring your friends and climb the leaderboard.', true),
    };
    return InfoBanner(
      tone: PillTone.success,
      icon: Icons.campaign_outlined,
      title: title,
      body: body,
      trailing: canApply ? const Icon(Icons.chevron_right) : null,
      onTap: canApply ? onApply : null,
    );
  }
}

class _ExpandableText extends StatefulWidget {
  const _ExpandableText({required this.text});
  final String text;

  @override
  State<_ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<_ExpandableText> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final long = widget.text.length > 280;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: _open || !long ? null : 5,
          overflow: _open || !long ? null : TextOverflow.ellipsis,
          style: context.text.bodyLarge?.copyWith(height: 1.5),
        ),
        if (long)
          TextButton(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => setState(() => _open = !_open),
            child: Text(_open ? 'Show less' : 'Read more'),
          ),
      ],
    );
  }
}
