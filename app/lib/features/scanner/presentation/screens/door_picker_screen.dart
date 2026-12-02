import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/scanner/domain/scan_doors.dart';
import 'package:ticklo/features/scanner/domain/scanner_failure.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// "Which door are you at?" (D-044): the main gate or a festival session.
/// With only one door it opens the scanner straight away.
class DoorPickerScreen extends ConsumerWidget {
  const DoorPickerScreen({super.key, required this.eventId, this.forcePick = false});
  final String eventId;

  /// Came from "Change door": always show the list.
  final bool forcePick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doors = ref.watch(scanDoorsProvider(eventId));
    final event = ref.watch(scanEventProvider(eventId)).value;

    return Scaffold(
      appBar: TAppBar(title: 'Which door are you at?', subtitle: event?.name),
      body: switch (doors) {
        AsyncData(:final value) when value.isEmpty => const MessageView(
          icon: Icons.block,
          title: 'Not allowed',
          body: 'You are not a gate volunteer for this event right now.',
        ),
        AsyncData(:final value) => _DoorList(eventId: eventId, doors: value, forcePick: forcePick),
        AsyncError(:final error) => MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load the doors',
          body: error is ScannerFailure ? error.message : 'Check your internet and try again.',
          action: OutlinedButton(
            onPressed: () => ref.invalidate(scanDoorsProvider(eventId)),
            child: const Text('Try again'),
          ),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _DoorList extends StatelessWidget {
  const _DoorList({required this.eventId, required this.doors, required this.forcePick});
  final String eventId;
  final ScanDoors doors;
  final bool forcePick;

  @override
  Widget build(BuildContext context) {
    final only = doors.onlyDoor;
    if (only != null && !forcePick) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.replace(AppRoutes.scanner(eventId, sessionId: only.sessionId));
      });
      return const Center(child: CircularProgressIndicator());
    }

    final now = DateTime.now();
    final sessions = doors.sortedSessions(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        if (doors.mainGate) ...[
          Text('Campus entry', style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant)),
          const SizedBox(height: 8),
          TCard(
            onTap: () => context.replace(AppRoutes.scanner(eventId)),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: context.tokens.successContainer, shape: BoxShape.circle),
                  child: Icon(Icons.door_front_door_outlined, color: context.colors.onSurface),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Main gate', style: context.text.titleMedium),
                      Text(
                        'Everyone with a ticket · once per ticket',
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (sessions.isNotEmpty) ...[
          Text(
            'Festival session doors',
            style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          Text(
            'Only tickets that include this session',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
        ],
        for (final s in sessions) ...[
          Opacity(
            opacity: s.hasEnded(now) ? 0.6 : 1,
            child: TCard(
              color: s.hasEnded(now) ? context.tokens.surfaceLow : null,
              borderColor: s.isHappening(now) ? context.colors.primary : null,
              borderWidth: s.isHappening(now) ? 1.5 : 1,
              onTap: () => context.replace(AppRoutes.scanner(eventId, sessionId: s.id)),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (s.isHappening(now)) ...[
                              const Pill('Now', tone: PillTone.brand, dense: true, icon: Icons.circle),
                              const SizedBox(width: 8),
                            ],
                            Text(
                              '${formatTime(s.startsAt)} to ${formatTime(s.endsAt)}',
                              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          [s.name, if (s.venue?.isNotEmpty == true) s.venue!].join(' · '),
                          style: context.text.titleMedium,
                        ),
                        Text(
                          s.hasEnded(now) ? 'Ended' : formatDay(s.startsAt),
                          style: context.text.bodySmall?.copyWith(color: context.colors.primary),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
