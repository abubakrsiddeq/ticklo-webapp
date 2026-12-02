import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/calendar.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/auth/presentation/widgets/login_sheet.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/presentation/widgets/poster_hero.dart';
import 'package:ticklo/features/events/presentation/widgets/share_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

/// A session's own page (D-070): banner, time, venue, seats, how to get in.
class SessionScreen extends ConsumerWidget {
  const SessionScreen({super.key, required this.eventId, required this.sessionId});
  final String eventId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(eventPageProvider(eventId));
    final p = page.value;
    final s = p?.sessions.where((x) => x.id == sessionId).firstOrNull;
    if (page.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (p == null || s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MessageView(icon: Icons.search_off_rounded, title: 'Session not found'),
      );
    }
    final now = DateTime.now();
    final ways = _waysIn(p, s, now);
    final canBook = ways.isNotEmpty && !s.full && s.startsAt.isAfter(now) && p.onSale(now);
    final url = Env.site(p.event.webPath).toString();
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PosterHero(
            url: s.posterUrl ?? p.event.posterUrl,
            name: s.name,
            height: 280,
            top: Row(
              children: [
                CircleIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
                const Spacer(),
                CircleIconButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Share',
                  onPressed: () =>
                      showShareSheet(context, title: s.name, url: url, message: '${s.name} at ${p.event.name}'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill('Inside ${p.event.name}', tone: PillTone.info),
                    Pill('${kindEmoji(s.kind)} ${kindLabel(s.kind)}', tone: PillTone.outline),
                    if (s.isNow(now)) const Pill('Now', tone: PillTone.brand),
                  ],
                ),
                const SizedBox(height: 10),
                Text(s.name, style: context.text.displaySmall),
                const SizedBox(height: 16),
                TCard(
                  child: Column(
                    children: [
                      _Line(
                        icon: Icons.schedule_rounded,
                        title: formatDate(s.startsAt),
                        body: '${formatTime(s.startsAt)} to ${formatTime(s.endsAt)} PKT',
                        trailing: s.endsAt.isAfter(now)
                            ? InkWell(
                                onTap: () => launchUrl(
                                  googleCalendarUrl(
                                    name: '${s.name} · ${p.event.name}',
                                    startsAt: s.startsAt,
                                    endsAt: s.endsAt,
                                    venue: s.venue ?? p.event.venue ?? '',
                                    url: url,
                                    details: s.description,
                                  ),
                                  mode: LaunchMode.externalApplication,
                                ),
                                child: const Pill('Add to calendar', tone: PillTone.success),
                              )
                            : null,
                      ),
                      if ((s.venue ?? p.event.venue)?.isNotEmpty == true) ...[
                        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
                        _Line(icon: Icons.location_on_outlined, title: s.venue ?? p.event.venue!),
                      ],
                      if (s.capacity != null) ...[
                        const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Divider()),
                        _Line(
                          icon: Icons.event_seat_outlined,
                          title: s.full ? 'Full' : '${s.remaining} of ${s.capacity} seats left',
                        ),
                      ],
                    ],
                  ),
                ),
                if (s.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 22),
                  Text('About', style: context.text.headlineSmall),
                  const SizedBox(height: 8),
                  Text(s.description!.trim(), style: context.text.bodyLarge?.copyWith(height: 1.5)),
                ],
                const SizedBox(height: 22),
                Text('How to get in', style: context.text.headlineSmall),
                const SizedBox(height: 8),
                if (ways.isEmpty)
                  Text(
                    'No ticket opens this session right now.',
                    style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  )
                else
                  for (final w in ways)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: TCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Icon(
                              w.$3 ? Icons.style_outlined : Icons.confirmation_number_outlined,
                              color: context.colors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(w.$1, style: context.text.titleSmall)),
                            Text(w.$2, style: context.text.titleSmall),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          onPressed: canBook
              ? () {
                  final own = p.ticketTypes.where(
                    (t) => !t.allSessions && t.sessionIds.contains(s.id) && p.canBuy(t, now),
                  );
                  final target = AppRoutes.book(p.event.id, ticketTypeId: own.firstOrNull?.id);
                  if (ref.read(currentUserProvider) == null) {
                    showLoginSheet(context, title: 'Log in to book ${s.name}', next: target);
                  } else {
                    context.push(target);
                  }
                }
              : null,
          child: Text(s.full ? 'Full' : (canBook ? 'Get ticket' : 'Not on sale')),
        ),
      ),
    );
  }

  /// (label, price, is a pass) for every ticket that opens this session.
  List<(String, String, bool)> _waysIn(EventPage p, FestivalSession s, DateTime now) => [
    for (final t in p.ticketTypes)
      if ((t.allSessions && s.passAccess) || t.sessionIds.contains(s.id))
        (
          t.allSessions ? '${t.name} (festival pass)' : t.name,
          formatPkr(t.priceNow(now), freeLabel: 'Free'),
          t.allSessions,
        ),
  ];
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.title, this.body, this.trailing});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: context.colors.primary),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.text.titleMedium),
            if (body != null)
              Text(body!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          ],
        ),
      ),
      ?trailing,
    ],
  );
}
