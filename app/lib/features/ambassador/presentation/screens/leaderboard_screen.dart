import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/data/ambassador_repository.dart';

/// AMB-10 leaderboard: top 10 with short names, my own line highlighted.
class LeaderboardScreen extends ConsumerWidget {
  const LeaderboardScreen({super.key, required this.eventId});
  final String eventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stats = ref.watch(ambassadorStatsProvider(eventId));
    final s = stats.value;
    return Scaffold(
      appBar: TAppBar(title: 'Leaderboard', subtitle: s == null ? null : '${s.eventName} · Top 10'),
      body: stats.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const MessageView(icon: Icons.wifi_off_rounded, title: 'Could not load'),
        data: (s) {
          if (s == null || !s.leaderboardOn) {
            return const MessageView(icon: Icons.leaderboard_outlined, title: 'The society hid the leaderboard');
          }
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                s.creditOn == 'scanned'
                    ? 'Ranked by tickets scanned at the gate. Organizers can hide the leaderboard at any time.'
                    : 'Ranked by approved tickets. Organizers can hide the leaderboard at any time.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              TCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (i, b) in s.board.indexed) ...[
                      if (i > 0) const Divider(),
                      Container(
                        color: b.me ? context.tokens.successContainer : null,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 36,
                              child: Text(
                                '#${b.rank}',
                                style: context.text.titleSmall?.copyWith(
                                  color: b.rank == 1 ? context.tokens.warning : null,
                                ),
                              ),
                            ),
                            Expanded(child: Text(b.me ? '${b.name} (You)' : b.name, style: context.text.titleSmall)),
                            Text(
                              '${b.tickets} ticket${b.tickets == 1 ? '' : 's'}',
                              style: context.text.labelMedium?.copyWith(color: b.me ? context.colors.primary : null),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (s.rank != null && s.rank! > 10) ...[
                const SizedBox(height: 12),
                Text('You are #${s.rank} of ${s.ambassadors}.', style: context.text.titleSmall),
              ],
            ],
          );
        },
      ),
    );
  }
}
