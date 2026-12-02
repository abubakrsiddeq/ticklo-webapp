import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/desk/data/desk_repository.dart';
import 'package:ticklo/features/desk/domain/sell_event.dart';
import 'package:ticklo/features/manage/data/manage_repository.dart';
import 'package:ticklo/features/manage/domain/managed_session.dart';
import 'package:ticklo/features/scanner/domain/scan_event.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// Event day hub (D-086): every event where I have a job today, with one big
/// card per job: at the gate (green), at the desk (amber), ambassador, and the
/// session doors I manage.
class EventDayScreen extends ConsumerWidget {
  const EventDayScreen({super.key});

  /// Opens a job, showing its 3-step guide the first time on this phone.
  static void openJob(BuildContext context, WidgetRef ref, String job, String eventId) {
    final prefs = ref.read(appPrefsProvider);
    if (!prefs.guideSeen(job)) {
      context.push(AppRoutes.jobGuide(job, eventId));
      return;
    }
    prefs.setLastJob(job);
    context.push(job == 'gate' ? AppRoutes.scanDoors(eventId) : AppRoutes.desk(eventId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gate = ref.watch(scanEventsProvider);
    final sell = ref.watch(sellEventsProvider);
    final managed = ref.watch(managedSessionsProvider);
    final last = ref.watch(appPrefsProvider).lastJob;
    final volunteerFor = [
      for (final m in ref.watch(membershipsProvider).value ?? const <Membership>[])
        if (m.role == 'scanner') m.orgName,
    ];

    if (gate.isLoading && sell.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final events = <String, _Day>{};
    for (final e in gate.value ?? const <ScanEvent>[]) {
      events.putIfAbsent(e.id, () => _Day(e.id, e.name, e.startsAt)).gate = e.sessionsOnly ? 'sessions' : 'gate';
    }
    for (final s in sell.value ?? const <SellEvent>[]) {
      final d = events.putIfAbsent(s.eventId, () => _Day(s.eventId, s.eventName, s.startsAt));
      if (s.hasPrinted) d.desk = true;
      if (s.refCode?.isNotEmpty == true) d.code = s.refCode;
    }
    for (final m in managed.value ?? const <ManagedSession>[]) {
      if (m.endsAt.isBefore(DateTime.now().subtract(const Duration(hours: 6)))) continue;
      events.putIfAbsent(m.eventId, () => _Day(m.eventId, m.eventName, m.startsAt)).sessions.add(m);
    }
    final days = events.values.toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    return Scaffold(
      appBar: TAppBar(
        title: 'Event day',
        subtitle: 'Pick your job to start',
        actions: [
          TextButton(
            onPressed: () => context.push(AppRoutes.jobGuide('gate', days.firstOrNull?.id ?? '-')),
            child: const Text('How it works'),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(scanEventsProvider)
            ..invalidate(sellEventsProvider)
            ..invalidate(managedSessionsProvider)
            ..invalidate(membershipsProvider);
        },
        child: days.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 80),
                  if (volunteerFor.isNotEmpty)
                    // D-120: on a society team as gate volunteer, but not added to an event.
                    MessageView(
                      icon: Icons.qr_code_scanner,
                      title: 'Not added to an event yet',
                      body:
                          'You are a gate volunteer for ${volunteerFor.join(', ')}. The organizer also has to add you '
                          'to each event: on the website, open the event and add you under Gate volunteers. '
                          'Then it shows here. Pull down to refresh.',
                    )
                  else
                    const MessageView(
                      icon: Icons.qr_code_scanner,
                      title: 'Nothing for event day yet',
                      body:
                          'Ask the organizer to add you as a gate volunteer or seller. Gate access ends 6 hours after an event.',
                    ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                children: [
                  for (final d in days) ...[
                    Pill(formatRelativeDay(d.startsAt, DateTime.now()), tone: PillTone.success, dense: true),
                    const SizedBox(height: 6),
                    Text(d.name, style: context.text.headlineSmall),
                    const SizedBox(height: 10),
                    if (d.gate != null) ...[
                      _JobCard(
                        green: true,
                        icon: Icons.qr_code_scanner_rounded,
                        title: 'At the gate',
                        body: d.gate == 'sessions'
                            ? 'Let people in at your session doors'
                            : 'Let people in · Main gate',
                        lastTime: last == 'gate',
                        onTap: () => openJob(context, ref, 'gate', d.id),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (d.desk) ...[
                      _JobCard(
                        green: false,
                        icon: Icons.point_of_sale_rounded,
                        title: 'At the desk',
                        body: 'Sell paper tickets. Nobody goes in from here',
                        lastTime: last == 'desk',
                        onTap: () => openJob(context, ref, 'desk', d.id),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (d.code != null) ...[
                      TCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ambassador', style: context.text.titleSmall),
                                  Text(
                                    'Code ${d.code}',
                                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(96, 38)),
                              onPressed: () => context.push(AppRoutes.promote(d.id)),
                              child: const Text('Share link'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (d.sessions.isNotEmpty) ...[
                      TCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text('Session doors you manage', style: context.text.titleSmall)),
                                Text('${d.sessions.length}', style: context.text.labelMedium),
                              ],
                            ),
                            const SizedBox(height: 8),
                            for (final s in d.sessions)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Material(
                                  color: context.tokens.surfaceLow,
                                  borderRadius: BorderRadius.circular(12),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(12),
                                    onTap: () => context.push(AppRoutes.manageSession(s.id)),
                                    child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(s.name, style: context.text.titleSmall),
                                                Text(
                                                  '${formatTime(s.startsAt)} · ${s.isCompetition ? 'Competition' : 'Session'}',
                                                  style: context.text.bodySmall,
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(Icons.chevron_right),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 16),
                  ],
                ],
              ),
      ),
    );
  }
}

class _Day {
  _Day(this.id, this.name, this.startsAt);
  final String id;
  final String name;
  final DateTime startsAt;
  String? gate;
  bool desk = false;
  String? code;
  final List<ManagedSession> sessions = [];
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.green,
    required this.icon,
    required this.title,
    required this.body,
    required this.lastTime,
    required this.onTap,
  });

  final bool green;
  final IconData icon;
  final String title;
  final String body;
  final bool lastTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final bg = green ? context.colors.primary : t.warningContainer;
    final fg = green ? Colors.white : t.warning;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: green ? null : Border.all(color: t.warning.withValues(alpha: 0.5), width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: fg),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(title, style: context.text.headlineSmall?.copyWith(color: fg)),
                  ),
                  if (lastTime)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
                      child: Text(
                        'Last time',
                        style: context.text.labelSmall?.copyWith(color: green ? context.colors.primary : t.warning),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                body,
                style: context.text.bodyMedium?.copyWith(color: green ? Colors.white : context.colors.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
