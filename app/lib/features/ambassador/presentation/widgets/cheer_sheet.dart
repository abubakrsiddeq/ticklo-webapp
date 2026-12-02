import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_stats.dart';
import 'package:ticklo/features/ambassador/presentation/share_helpers.dart';

/// "New ticket! You're #2 now": shown when a ticket is counted for me live.
Future<void> showCheerSheet(BuildContext context, {required AmbassadorStats before, required AmbassadorStats now}) {
  final gained = now.creditedTickets - before.creditedTickets;
  final earned = now.rewardPaisa - before.rewardPaisa;
  final top = now.board.where((b) => b.rank == 1).firstOrNull;
  final away = top == null || now.rank == 1 ? 0 : (top.tickets - now.creditedTickets).clamp(0, 9999);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: c.tokens.successContainer, shape: BoxShape.circle),
              child: Icon(Icons.trending_up_rounded, size: 36, color: c.colors.primary),
            ),
            const SizedBox(height: 12),
            if (before.rank != null && now.rank != null && now.rank! < before.rank!)
              Pill('Rank #${before.rank} to #${now.rank}', tone: PillTone.warning, dense: true),
            const SizedBox(height: 8),
            Text(
              now.rank == null ? 'New ticket!' : "New ticket! You're #${now.rank} now",
              style: c.text.displaySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              '$gained ${gained == 1 ? 'ticket' : 'tickets'} using your code ${now.code} for ${now.eventName} just counted.',
              textAlign: TextAlign.center,
              style: c.text.bodyMedium?.copyWith(color: c.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            TCard(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _stat(c, '${now.creditedTickets}', 'Tickets'),
                  _stat(c, earned > 0 ? '+${formatPkr(earned)}' : '-', 'Just earned', green: true),
                  _stat(c, now.rank == 1 ? '#1' : '$away away', now.rank == 1 ? 'Top spot' : 'From #1'),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                shareOnWhatsApp(ambassadorMessage(now));
              },
              child: Text(now.rank == 1 ? 'Share to stay #1' : 'Share link to reach #1'),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(c);
                context.push(AppRoutes.leaderboard(now.eventId));
              },
              child: const Text('View leaderboard'),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _stat(BuildContext c, String v, String l, {bool green = false}) => Column(
  children: [
    Text(v, style: c.text.titleLarge?.copyWith(color: green ? c.colors.primary : null)),
    Text(l, style: c.text.bodySmall?.copyWith(color: c.colors.onSurfaceVariant)),
  ],
);
