import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';

/// AMB-08 Rewards given (design 107): what each ambassador earned, what the
/// society handed over (money or a gift) and what is still due. TickLO never
/// holds or sends money; this is the society's own record.
class RewardsGivenScreen extends StatelessWidget {
  const RewardsGivenScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => AmbassadorScaffold(
    society: society,
    event: event,
    title: 'Rewards given',
    actions: (context, data, key) => [
      if (data.editable && data.rows.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton.icon(
            onPressed: () => showFormSheet<void>(context, PayoutSheet(data: data, eventKey: key)),
            icon: const Icon(Icons.add),
            label: const Text('Log'),
          ),
        ),
    ],
    builder: (context, data, key) {
      final t = data.totals;
      final due = rewardDue(t.rewardPaisa, t.paidPaisa);
      final owed = [...data.rows]..sort((a, b) => b.duePaisa.compareTo(a.duePaisa));
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.tokens.night, borderRadius: BorderRadius.circular(22)),
            child: Row(
              children: [
                _Total('Earned', t.rewardPaisa, context.tokens.onNight),
                _Total('Given', t.paidPaisa, context.tokens.onNight),
                _Total('Due', due, due > 0 ? context.tokens.nightAccent : context.tokens.onNight),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text('What your society handed over. TickLO never holds or sends money.', style: muted),
          const SizedBox(height: 16),
          if (data.rows.isEmpty)
            TCard(child: Text('No ambassadors yet, so no rewards to track.', style: context.text.bodyMedium))
          else ...[
            Text('By ambassador', style: context.text.titleMedium),
            const SizedBox(height: 10),
            for (final r in owed) ...[
              TCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(r.name, style: context.text.titleSmall),
                              Text(
                                r.refCode,
                                style: monoStyle(size: 12, color: context.colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (data.editable)
                          r.duePaisa > 0
                              ? FilledButton(
                                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                                  onPressed: () => showFormSheet<void>(
                                    context,
                                    PayoutSheet(data: data, eventKey: key, sellerId: r.sellerId),
                                  ),
                                  child: Text('Give ${formatPkr(r.duePaisa)}'),
                                )
                              : OutlinedButton(
                                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                                  onPressed: () => showFormSheet<void>(
                                    context,
                                    PayoutSheet(data: data, eventKey: key, sellerId: r.sellerId),
                                  ),
                                  child: const Text('Log'),
                                ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _Small('Earned', formatPkr(r.rewardPaisa, freeLabel: 'Rs 0')),
                        _Small('Given', formatPkr(r.paidPaisa, freeLabel: 'Rs 0')),
                        _Small(
                          'Due',
                          r.duePaisa > 0 ? formatPkr(r.duePaisa) : 'Settled',
                          color: r.duePaisa > 0 ? context.tokens.danger : context.tokens.success,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 8),
          Text('Entries', style: context.text.titleMedium),
          const SizedBox(height: 10),
          if (data.payouts.isEmpty)
            Text('Nothing recorded yet. Use "Give" or "Log" above.', style: muted)
          else
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  for (final (i, p) in data.payouts.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    _PayoutRow(payout: p, data: data, eventKey: key),
                  ],
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.paisa, this.color);
  final String label;
  final int paisa;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelMedium?.copyWith(color: context.tokens.onNight.withValues(alpha: 0.8))),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            formatPkr(paisa, freeLabel: 'Rs 0'),
            style: context.text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w800),
          ),
        ),
      ],
    ),
  );
}

class _Small extends StatelessWidget {
  const _Small(this.label, this.value, {this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant)),
        Text(value, style: context.text.titleSmall?.copyWith(color: color)),
      ],
    ),
  );
}

class _PayoutRow extends ConsumerWidget {
  const _PayoutRow({required this.payout, required this.data, required this.eventKey});
  final Payout payout;
  final AmbassadorData data;
  final EventKey eventKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = payout;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: p.gift ? context.tokens.warningContainer : context.tokens.successContainer,
        child: Icon(
          p.gift ? Icons.redeem_outlined : Icons.payments_outlined,
          color: p.gift ? context.tokens.warning : context.tokens.success,
          size: 20,
        ),
      ),
      title: Text(data.nameOf(p.sellerId), style: context.text.titleSmall),
      subtitle: Text(
        [if (p.note?.isNotEmpty == true) p.note!, formatShortDateTime(p.createdAt)].join(' · '),
        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            p.gift ? 'Gift' : formatPkr(p.amountPaisa),
            style: context.text.titleSmall?.copyWith(color: p.amountPaisa < 0 ? context.tokens.danger : null),
          ),
          if (data.editable)
            IconButton(
              tooltip: 'Delete entry',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Delete this entry?'),
                    content: const Text('The due amount goes back up.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
                      TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  await runAmbassadorAction(context, ref, eventKey, 'ambassadors.deletePayout', [data.org.slug, p.id]);
                }
              },
            ),
        ],
      ),
    );
  }
}
