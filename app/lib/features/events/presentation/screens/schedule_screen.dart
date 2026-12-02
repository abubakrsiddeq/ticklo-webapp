import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/presentation/session_actions.dart';
import 'package:ticklo/features/events/presentation/widgets/session_tile.dart';

/// FES-04 festival schedule: day tabs, kind filter, sessions with seats and
/// one clear action each.
class ScheduleScreen extends ConsumerStatefulWidget {
  const ScheduleScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends ConsumerState<ScheduleScreen> {
  int _day = 0;
  String _kind = '';

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(eventPageProvider(widget.eventId));
    return Scaffold(
      appBar: TAppBar(title: 'Schedule', subtitle: page.value?.event.name),
      body: page.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load the schedule',
          action: FilledButton(
            onPressed: () => ref.invalidate(eventPageProvider(widget.eventId)),
            child: const Text('Try again'),
          ),
        ),
        data: (p) {
          if (p == null || p.sessions.isEmpty) {
            return const MessageView(icon: Icons.event_note_outlined, title: 'No sessions yet');
          }
          final days = <DateTime, List<FestivalSession>>{};
          for (final s in p.sessions) {
            final d = toPkt(s.startsAt);
            days.putIfAbsent(DateTime(d.year, d.month, d.day), () => []).add(s);
          }
          final keys = days.keys.toList()..sort();
          final day = _day.clamp(0, keys.length - 1);
          final kinds = {for (final s in p.sessions) s.kind}.toList();
          final shown = days[keys[day]]!.where((s) => _kind.isEmpty || s.kind == _kind).toList();
          final now = DateTime.now();
          final clashesToday = <String>{};
          for (var i = 0; i < shown.length; i++) {
            for (var j = i + 1; j < shown.length; j++) {
              if (shown[i].overlaps(shown[j])) clashesToday.addAll([shown[i].id, shown[j].id]);
            }
          }
          return ListView(
            padding: const EdgeInsets.only(top: 14, bottom: 32),
            children: [
              ChipTabs(
                tabs: [
                  for (var i = 0; i < keys.length; i++)
                    ChipTab('Day ${i + 1} · ${DateFormat('EEE d MMM', 'en_US').format(keys[i])}'),
                ],
                selected: day,
                onChanged: (i) => setState(() => _day = i),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    for (final k in ['', ...kinds]) ...[
                      ChoiceChip(
                        label: Text(k.isEmpty ? 'All kinds' : '${kindEmoji(k)} ${kindLabel(k)}'),
                        selected: _kind == k,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _kind = k),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (clashesToday.length > 1) ...[
                      const InfoBanner(
                        tone: PillTone.warning,
                        icon: Icons.warning_amber_rounded,
                        title: 'Some sessions overlap',
                        body: 'Sessions marked "Clash" run at the same time. Pick the one you want most.',
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (shown.isEmpty)
                      Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Nothing of this kind on this day.',
                          textAlign: TextAlign.center,
                          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ),
                    for (final s in shown) ...[
                      Builder(
                        builder: (context) {
                          final a = sessionAction(p, s, now);
                          return Stack(
                            children: [
                              SessionTile(
                                session: s,
                                action: a.label,
                                actionEnabled: a.enabled,
                                onTap: () => context.push(sessionRoute(p.event.id, s)),
                              ),
                              if (clashesToday.contains(s.id))
                                const Positioned(
                                  right: 10,
                                  top: 10,
                                  child: Pill('Clash', tone: PillTone.warning, dense: true),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
