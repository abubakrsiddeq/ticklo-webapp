import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';

/// A booking in progress. A tap opens it in the app: pay and upload, or see
/// the review status (D-105).
class PendingOrderTile extends StatelessWidget {
  const PendingOrderTile({super.key, required this.order});
  final PendingOrder order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        title: Text(order.eventName, style: theme.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${order.refCode} · ${formatPkr(order.totalPaisa, freeLabel: 'Free')}',
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusChip(status: order.effectiveStatus(now)),
            const SizedBox(width: 6),
            Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
        onTap: () => context.push(AppRoutes.order(order.id)),
      ),
    );
  }
}
