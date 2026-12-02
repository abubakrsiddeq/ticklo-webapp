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
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/manage/data/manage_repository.dart';

/// FES-12 My sessions: the festival sessions and competitions I run.
class MySessionsScreen extends ConsumerWidget {
  const MySessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(managedSessionsProvider);
    return Scaffold(
      appBar: const TAppBar(title: 'My sessions', subtitle: 'Sessions and competitions you run'),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load',
          action: FilledButton(
            onPressed: () => ref.invalidate(managedSessionsProvider),
            child: const Text('Try again'),
          ),
        ),
        data: (rows) => rows.isEmpty
            ? const MessageView(
                icon: Icons.event_note_outlined,
                title: 'No sessions to manage',
                body: 'When an organizer makes you a session manager, the session shows here.',
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  for (final s in rows) ...[
                    TCard(
                      onTap: () => context.push(AppRoutes.manageSession(s.id)),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Pill(
                                      '${kindEmoji(s.kind)} ${kindLabel(s.kind)}',
                                      tone: PillTone.outline,
                                      dense: true,
                                    ),
                                    const SizedBox(width: 6),
                                    if (!DateTime.now().isBefore(s.startsAt) && DateTime.now().isBefore(s.endsAt))
                                      const Pill('Now', tone: PillTone.brand, dense: true),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(s.name, style: context.text.titleMedium),
                                Text(
                                  '${s.eventName} · ${formatShortDateTime(s.startsAt)}',
                                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
      ),
    );
  }
}
