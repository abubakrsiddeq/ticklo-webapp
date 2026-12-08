import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_order_screen.dart' show DisputeCard;

/// ADM-05 Disputes and fraud (design 117): open disputes to resolve, payments
/// flagged as possible duplicates, and buyers with 3 or more rejected proofs.
class AdminFraudScreen extends ConsumerWidget {
  const AdminFraudScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminGate(
    title: 'Disputes & fraud',
    builder: (context) {
      final async = ref.watch(adminFraudProvider);
      final f = async.value;
      final open = f?.disputes.where((d) => d.open).toList() ?? const <AdminDispute>[];
      return Scaffold(
        appBar: TAppBar(
          title: 'Disputes & fraud',
          subtitle: f == null ? null : '${open.length} disputes · ${f.flags.length} duplicates',
          center: true,
        ),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminFraudProvider);
            await ref.read(adminFraudProvider.future);
          },
          builder: (f) {
            final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
            final resolved = f.disputes.where((d) => !d.open).toList();
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
              children: [
                AdminSection('Open disputes (${open.length})'),
                if (open.isEmpty)
                  Text('No open disputes.', style: muted)
                else
                  for (final d in open) ...[DisputeCard(dispute: d), const SizedBox(height: 10)],
                AdminSection('Duplicate flags (${f.flags.length})'),
                if (f.flags.isEmpty)
                  Text('No payments flagged in the last 30 days.', style: muted)
                else
                  for (final d in f.flags) ...[_FlagCard(flag: d), const SizedBox(height: 10)],
                AdminSection('3+ rejected payments (${f.repeat.length})'),
                if (f.repeat.isEmpty)
                  Text('No buyer has 3 or more rejected proofs.', style: muted)
                else
                  TCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    child: Column(
                      children: [
                        for (final (i, r) in f.repeat.indexed) ...[
                          if (i > 0) const Divider(height: 1),
                          _RepeatRow(row: r),
                        ],
                      ],
                    ),
                  ),
                if (resolved.isNotEmpty) ...[
                  AdminSection('Recently resolved (${resolved.length})'),
                  for (final d in resolved.take(10)) ...[DisputeCard(dispute: d), const SizedBox(height: 10)],
                ],
              ],
            );
          },
        ),
      );
    },
  );
}

class _FlagCard extends StatelessWidget {
  const _FlagCard({required this.flag});
  final DuplicateFlag flag;

  @override
  Widget build(BuildContext context) {
    final d = flag;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      borderColor: context.tokens.warning.withValues(alpha: 0.35),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.transactionId != null && d.reasons.contains('transaction_id')
                      ? 'Same TID: ${d.transactionId}'
                      : 'Possible duplicate (${d.why})',
                  style: context.text.titleSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  'TL-${d.order.refCode} · ${formatPkr(d.order.totalPaisa, freeLabel: 'Free')} · ${d.orgName ?? d.order.eventName ?? ''}',
                  style: context.text.bodyMedium,
                ),
                Text(
                  [d.order.buyerName ?? '-', ?d.userEmail, formatShortDateTime(d.createdAt)].join(' · '),
                  style: muted,
                ),
                if (d.userSuspended) ...[
                  const SizedBox(height: 4),
                  const Pill('Buyer suspended', dense: true, tone: PillTone.danger),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
            onPressed: () => context.push(AppRoutes.adminItem('orders', d.order.id)),
            child: const Text('Inspect'),
          ),
        ],
      ),
    );
  }
}

class _RepeatRow extends ConsumerWidget {
  const _RepeatRow({required this.row});
  final RepeatRejection row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = row;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => context.push(AppRoutes.adminItem('users', r.userId)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(r.email ?? r.name ?? 'Account', style: context.text.titleSmall),
                  Text(
                    [
                      '${r.count} rejected proofs',
                      if (r.phone != null) formatPhone(r.phone),
                      if (r.lastAt != null) 'last ${formatShortDateTime(r.lastAt!)}',
                    ].join(' · '),
                    style: muted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (r.suspended)
            const Pill('Suspended', dense: true, tone: PillTone.danger)
          else
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40), foregroundColor: context.tokens.danger),
              onPressed: () => askReason(
                context,
                ref,
                title: 'Suspend ${r.email ?? r.name ?? 'this buyer'}?',
                body: '${r.count} of their payment proofs were rejected. They are logged out and cannot buy tickets.',
                placeholder: 'e.g. Repeated fake payment screenshots',
                submitLabel: 'Suspend',
                destructive: true,
                action: 'admin.setUserSuspended',
                args: (v) => [r.userId, true, v.reason],
                refresh: [adminFraudProvider, adminHomeProvider],
              ),
              child: const Text('Suspend'),
            ),
        ],
      ),
    );
  }
}
