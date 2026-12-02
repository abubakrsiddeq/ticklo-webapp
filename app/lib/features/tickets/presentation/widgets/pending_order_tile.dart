import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/booking/presentation/widgets/hold_timer.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';

/// A booking in progress: pay and upload (with the hold timer), in review, or rejected.
class PendingOrderTile extends StatelessWidget {
  const PendingOrderTile({super.key, required this.order});
  final PendingOrder order;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final status = order.effectiveStatus(now);
    Future<Object?> open() => context.push(AppRoutes.order(order.id));
    return TCard(
      onTap: open,
      borderColor: status == 'awaiting_payment' ? context.colors.primary.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Ref ${order.refCode}', style: monoStyle(size: 12, color: context.colors.onSurfaceVariant)),
              ),
              if (status == 'awaiting_payment' && order.holdExpiresAt != null)
                Ticking(
                  until: order.holdExpiresAt!,
                  builder: (context, left) => Pill(
                    '${mmss(left)} left',
                    tone: left.inMinutes < 10 ? PillTone.danger : PillTone.warning,
                    dense: true,
                  ),
                )
              else
                StatusChip(status: status),
            ],
          ),
          const SizedBox(height: 4),
          Text(order.eventName, style: context.text.headlineSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(
            status == 'awaiting_payment'
                ? '${formatPkr(order.totalPaisa)} to pay'
                : status == 'rejected'
                ? 'Payment not approved: open to see why'
                : 'The society is checking your payment',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          if (status == 'awaiting_payment' || status == 'rejected') ...[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: open,
              child: Text(status == 'rejected' ? 'See reason and upload again' : 'Resume payment & upload proof'),
            ),
          ],
        ],
      ),
    );
  }
}
