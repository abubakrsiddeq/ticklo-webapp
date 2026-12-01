import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';

/// One event on My tickets with a row per ticket (like the web's Group).
class TicketGroupCard extends StatelessWidget {
  const TicketGroupCard({super.key, required this.group, this.dimmed = false});
  final TicketGroup group;

  /// Past events are shown a little faded.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = group.event;
    final muted = theme.colorScheme.onSurfaceVariant;

    return Opacity(
      opacity: dimmed ? 0.75 : 1,
      child: Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox.square(
                      dimension: 72,
                      child: Poster(url: e.posterUrl, name: e.name),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.name, style: theme.textTheme.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text(e.societyName, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                        const SizedBox(height: 4),
                        Text(formatEventRange(e.startsAt, e.endsAt), style: theme.textTheme.bodySmall),
                        if (e.venue?.isNotEmpty == true)
                          Text(
                            e.venue!,
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            for (final (i, t) in group.tickets.indexed) ...[
              if (i > 0) const Divider(height: 1, indent: 16),
              ListTile(
                minTileHeight: 56,
                leading: Icon(Icons.confirmation_number_outlined, color: theme.colorScheme.primary),
                title: Text(t.ticketTypeName, style: theme.textTheme.titleSmall),
                subtitle: Text('#${i + 1} · ${t.code}', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    StatusChip(status: t.effectiveStatus),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right, color: muted),
                  ],
                ),
                onTap: () => context.push(AppRoutes.ticket(t.id)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
