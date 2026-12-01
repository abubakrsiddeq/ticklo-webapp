import 'package:flutter/material.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:url_launcher/url_launcher.dart';

/// A booking in progress. Paying and uploading the screenshot happen on the
/// website for now (D-100), so a tap opens the right checkout page there.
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
            Icon(Icons.open_in_new, size: 18, color: theme.colorScheme.onSurfaceVariant),
          ],
        ),
        onTap: () => launchUrl(Env.site(order.webPath(now)), mode: LaunchMode.externalApplication),
      ),
    );
  }
}
