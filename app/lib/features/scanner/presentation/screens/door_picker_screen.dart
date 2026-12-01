import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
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
      appBar: AppBar(title: Text(event?.name ?? 'Scan tickets')),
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

    final theme = Theme.of(context);
    final now = DateTime.now();
    final muted = theme.colorScheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Text('Which door are you at?', style: theme.textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          'The scanner only lets in tickets that are valid for this door.',
          style: theme.textTheme.bodyMedium?.copyWith(color: muted),
        ),
        const SizedBox(height: 16),
        if (doors.mainGate)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: Icon(Icons.door_front_door_outlined, color: theme.colorScheme.primary, size: 32),
              title: const Text('Main gate'),
              subtitle: const Text('Everyone with a ticket · once per ticket'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.replace(AppRoutes.scanner(eventId)),
            ),
          ),
        for (final s in doors.sortedSessions(now)) ...[
          const SizedBox(height: 10),
          Opacity(
            opacity: s.hasEnded(now) ? 0.6 : 1,
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                title: Row(
                  children: [
                    Flexible(child: Text(s.name, overflow: TextOverflow.ellipsis)),
                    if (s.isHappening(now)) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16A34A),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text('Now', style: TextStyle(color: Colors.white, fontSize: 12)),
                      ),
                    ],
                  ],
                ),
                subtitle: Text(
                  'Only tickets that include this session\n'
                  '${formatShortDateTime(s.startsAt)} to ${formatTime(s.endsAt)}'
                  '${s.venue?.isNotEmpty == true ? ' · ${s.venue}' : ''}${s.hasEnded(now) ? ' · ended' : ''}',
                ),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.replace(AppRoutes.scanner(eventId, sessionId: s.id)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
