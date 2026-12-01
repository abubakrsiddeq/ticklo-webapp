import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';

/// One event in the list: poster with date badge, name, society, time, price.
class EventCard extends StatelessWidget {
  const EventCard({super.key, required this.event});
  final EventSummary event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (day, month) = dateBadge(event.startsAt);
    final price = priceFrom(event.prices);
    final uni = event.society.university?.label;

    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.eventDetails(event.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Poster(url: event.posterUrl, name: event.name),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(day, style: theme.textTheme.titleLarge?.copyWith(color: Colors.black, height: 1)),
                          Text(month, style: theme.textTheme.labelSmall?.copyWith(color: Colors.black54)),
                        ],
                      ),
                    ),
                  ),
                  if (event.isCancelled)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: Chip(
                        label: const Text('Cancelled'),
                        backgroundColor: theme.colorScheme.error,
                        labelStyle: const TextStyle(color: Colors.white),
                        side: BorderSide.none,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.name, style: theme.textTheme.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text(
                    [event.society.name, ?uni].join(' · '),
                    style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.schedule, size: 16, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '${formatDate(event.startsAt)}, ${formatTime(event.startsAt)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                      if (price.isNotEmpty)
                        Text(price, style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.primary)),
                    ],
                  ),
                  if (event.venue?.isNotEmpty == true) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.place_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            event.venue!,
                            style: theme.textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
