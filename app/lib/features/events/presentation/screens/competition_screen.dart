import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/auth/presentation/widgets/login_sheet.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/presentation/widgets/poster_hero.dart';
import 'package:ticklo/features/events/presentation/widgets/results_card.dart';
import 'package:ticklo/features/events/presentation/widgets/share_sheet.dart';

/// A competition (FES-08): teams or individuals, fee, places left, deadline,
/// how shortlisting works, results; Register or Apply.
class CompetitionScreen extends ConsumerWidget {
  const CompetitionScreen({super.key, required this.eventId, required this.sessionId});
  final String eventId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(eventPageProvider(eventId));
    if (page.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final p = page.value;
    final s = p?.sessions.where((x) => x.id == sessionId).firstOrNull;
    if (p == null || s == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MessageView(icon: Icons.search_off_rounded, title: 'Competition not found'),
      );
    }
    final now = DateTime.now();
    final open = s.registrationOpen(now) && !p.event.isCancelled && !p.paused;
    final fee = s.feePaisa ?? 0;
    final feeText = fee == 0
        ? 'Free entry'
        : '${formatPkr(fee)} ${s.isTeam ? (s.feeMode == 'per_member' ? 'per member' : 'per team') : 'per person'}';
    final waitlist = p.waitlistFor(sessionId: s.id);

    void register() {
      final target = AppRoutes.registerTeam(p.event.id, s.id);
      if (ref.read(currentUserProvider) == null) {
        showLoginSheet(context, title: 'Log in to register for ${s.name}', next: target);
      } else {
        context.push(target);
      }
    }

    Future<void> joinWaitlist() async {
      final messenger = ScaffoldMessenger.of(context);
      if (ref.read(currentUserProvider) == null) {
        await showLoginSheet(
          context,
          title: 'Log in to join the waitlist',
          next: AppRoutes.competition(eventId, sessionId),
        );
        return;
      }
      try {
        await ref.read(eventPageRepositoryProvider).joinWaitlist(sessionId: s.id);
        messenger.showSnackBar(const SnackBar(content: Text('You are on the waitlist for a place.')));
      } on Object catch (e) {
        messenger.showSnackBar(SnackBar(content: Text(friendlyDbError(e, fallback: 'Could not join the waitlist.'))));
      }
      ref.invalidate(eventPageProvider(eventId));
    }

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          PosterHero(
            url: s.posterUrl ?? p.event.posterUrl,
            name: s.name,
            height: 260,
            top: Row(
              children: [
                CircleIconButton(icon: Icons.arrow_back, tooltip: 'Back', onPressed: () => context.pop()),
                const Spacer(),
                CircleIconButton(
                  icon: Icons.ios_share_rounded,
                  tooltip: 'Share',
                  onPressed: () => showShareSheet(
                    context,
                    title: s.name,
                    url: Env.site(p.event.webPath).toString(),
                    message: '${s.name} at ${p.event.name}: registration is open',
                  ),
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
                  children: [
                    const Pill('🏆 Competition', tone: PillTone.outline),
                    if (p.event.isFestival) Pill('Inside ${p.event.name}', tone: PillTone.info),
                  ],
                ),
                const SizedBox(height: 10),
                Text(s.name, style: context.text.displaySmall),
                const SizedBox(height: 16),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    _Fact(
                      icon: Icons.groups_2_outlined,
                      label: s.isTeam ? 'Teams' : 'Who',
                      value: s.isTeam ? '${s.teamMin}–${s.teamMax} members' : 'Individuals',
                    ),
                    _Fact(icon: Icons.payments_outlined, label: 'Entry', value: feeText),
                    _Fact(
                      icon: Icons.event_seat_outlined,
                      label: 'Places left',
                      value: s.remaining == null ? 'Open' : (s.full ? 'Full' : '${s.remaining} of ${s.capacity}'),
                    ),
                    _Fact(
                      icon: Icons.timer_outlined,
                      label: 'Registration closes',
                      value: formatShortDateTime(s.registrationEndsAt ?? s.startsAt),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TCard(
                  child: Row(
                    children: [
                      Icon(Icons.schedule_rounded, color: context.colors.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          [
                            formatEventRange(s.startsAt, s.endsAt),
                            if (s.venue?.isNotEmpty == true) s.venue!,
                          ].join('\n'),
                          style: context.text.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                if (s.needsApproval) ...[
                  const SizedBox(height: 12),
                  const InfoBanner(
                    icon: Icons.how_to_reg_outlined,
                    title: 'Shortlisting',
                    body: 'Apply first. If you are accepted, pay within 48 hours to keep your place.',
                  ),
                ],
                if (s.results.isNotEmpty) ...[const SizedBox(height: 16), ResultsCard(session: s)],
                if (s.description?.trim().isNotEmpty == true) ...[
                  const SizedBox(height: 22),
                  Text('Rules and details', style: context.text.headlineSmall),
                  const SizedBox(height: 8),
                  Text(s.description!.trim(), style: context.text.bodyLarge?.copyWith(height: 1.5)),
                ],
                if (s.full && open) ...[
                  const SizedBox(height: 16),
                  if (waitlist == null)
                    OutlinedButton(onPressed: joinWaitlist, child: const Text('Join the waitlist'))
                  else
                    InfoBanner(
                      icon: Icons.hourglass_top_rounded,
                      title: waitlist.isOffered ? 'A place is held for you' : "You're #${waitlist.position} in line",
                      body: waitlist.isOffered
                          ? 'Register before ${formatTime(waitlist.offerExpiresAt!)}.'
                          : 'We will tell you when a place opens up.',
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        leading: PriceSummary(caption: 'Entry', value: fee == 0 ? 'Free' : formatPkr(fee)),
        child: FilledButton(
          onPressed: open && (!s.full || (waitlist?.isOffered ?? false)) ? register : null,
          child: Text(!open ? 'Registration closed' : (s.full ? 'Full' : (s.needsApproval ? 'Apply' : 'Register'))),
        ),
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => TCard(
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: context.colors.primary),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label, style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant)),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(value, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
      ],
    ),
  );
}

/// Exposed for tests: does a session accept registrations now?
bool canRegister(FestivalSession s, DateTime now) => s.registrationOpen(now) && !s.full;
