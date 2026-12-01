import 'package:flutter/material.dart';

import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/events/domain/ticket_type.dart';

/// A ticket type with its price and how many are left.
class TicketTypeTile extends StatelessWidget {
  const TicketTypeTile({super.key, required this.type});
  final TicketType type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(type.name, style: theme.textTheme.titleMedium),
                  if (type.description?.trim().isNotEmpty == true) ...[
                    const SizedBox(height: 2),
                    Text(
                      type.description!.trim(),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(formatPkr(type.pricePaisa, freeLabel: 'Free'), style: theme.textTheme.titleMedium),
                if (type.soldOut)
                  Text('Sold out', style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.error))
                else if (type.remaining <= 10)
                  Text(
                    '${type.remaining} left',
                    style: theme.textTheme.labelSmall?.copyWith(color: theme.colorScheme.primary),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
