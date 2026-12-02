import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';

/// All my tickets for one event: when, how many, and one button to the QR.
class TicketGroupCard extends StatelessWidget {
  const TicketGroupCard({super.key, required this.group, this.past = false});
  final TicketGroup group;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final e = group.event;
    final now = DateTime.now();
    final n = group.tickets.length;
    final festival = e.hasSessions;
    final usable = group.tickets.where((t) => t.display == TicketDisplay.qr).length;
    final when = e.endsAt.difference(e.startsAt).inHours >= 20
        ? formatWhen(e.startsAt, e.endsAt)
        : formatRelativeDay(e.startsAt, now);
    final types = {for (final t in group.tickets) t.ticketTypeName}.join(', ');
    return Opacity(
      opacity: past ? 0.7 : 1,
      child: TCard(
        onTap: () => context.push(AppRoutes.ticket(group.tickets.first.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: Poster(url: e.posterUrl, name: e.name, compact: true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Pill(
                              e.isCancelled ? 'Cancelled' : (past ? formatDay(e.startsAt) : when),
                              tone: e.isCancelled
                                  ? PillTone.danger
                                  : (past ? PillTone.neutral : (festival ? PillTone.info : PillTone.success)),
                              dense: true,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            festival ? '$n pass${n == 1 ? '' : 'es'}' : '$n ticket${n == 1 ? '' : 's'}',
                            style: context.text.labelSmall?.copyWith(color: context.colors.primary, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(e.name, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(
                        [if (e.venue?.isNotEmpty == true) e.venue!, types].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (!past && usable > 0) ...[
              const SizedBox(height: 12),
              festival
                  ? OutlinedButton.icon(
                      onPressed: () => context.push(AppRoutes.ticket(group.tickets.first.id)),
                      icon: Icon(Icons.qr_code_2_rounded, color: context.colors.primary),
                      label: Text(n == 1 ? 'Open festival pass' : 'Open festival passes ($n)'),
                    )
                  : FilledButton.icon(
                      onPressed: () => context.push(AppRoutes.ticket(group.tickets.first.id)),
                      icon: const Icon(Icons.qr_code_2_rounded),
                      label: Text(n == 1 ? 'Open QR ticket' : 'Open QR tickets ($n)'),
                    ),
            ],
          ],
        ),
      ),
    );
  }
}
