import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/desk/data/desk_repository.dart';
import 'package:ticklo/features/desk/domain/stock_ticket.dart';
import 'package:ticklo/features/scanner/presentation/widgets/gate_sale_picker.dart';

/// My sales (SAL-05): my serial ranges, sold / free / returned, cash I hold by
/// method. Organizers can undo a sale.
class MySalesScreen extends ConsumerWidget {
  const MySalesScreen({super.key, required this.eventId});
  final String eventId;

  /// "QWL-0001 to QWL-0050" groups of consecutive serials.
  static List<String> ranges(List<StockTicket> list) {
    final out = <String>[];
    for (var i = 0; i < list.length; i++) {
      var j = i;
      while (j + 1 < list.length && list[j + 1].serialNo == list[j].serialNo + 1) {
        j++;
      }
      out.add(i == j ? list[i].serial : '${list[i].serial} to ${list[j].serial}');
      i = j;
    }
    return out;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(stockProvider(eventId));
    final events = ref.watch(sellEventsProvider).value ?? const [];
    final organizer = events.where((e) => e.eventId == eventId).firstOrNull?.isOrganizer ?? false;
    return Scaffold(
      appBar: const TAppBar(title: 'My sales & cash'),
      body: stock.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load',
          action: FilledButton(onPressed: () => ref.invalidate(stockProvider(eventId)), child: const Text('Try again')),
        ),
        data: (list) {
          if (list.isEmpty) {
            return const MessageView(icon: Icons.inventory_2_outlined, title: 'No paper tickets given to you yet');
          }
          final sold = list.where((t) => t.saleStatus == 'sold').toList();
          final comp = list.where((t) => t.saleStatus == 'comp').length;
          final returned = list.where((t) => t.saleStatus == 'returned').length;
          final byMethod = <String, int>{};
          for (final t in sold) {
            byMethod[t.method ?? 'cash'] = (byMethod[t.method ?? 'cash'] ?? 0) + t.amountPaisa;
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(stockProvider(eventId)),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Your serial ranges', style: context.text.titleSmall),
                      const SizedBox(height: 6),
                      for (final r in ranges(list)) Text(r, style: monoStyle(size: 14)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _box(context, '${sold.length}', 'Sold'),
                    const SizedBox(width: 8),
                    _box(context, '$comp', 'Free'),
                    const SizedBox(width: 8),
                    _box(context, '$returned', 'Returned'),
                    const SizedBox(width: 8),
                    _box(context, '${list.where((t) => t.saleStatus == 'in_stock').length}', 'Left'),
                  ],
                ),
                const SizedBox(height: 12),
                TCard(
                  color: context.tokens.warningContainer,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Money you hold', style: context.text.titleSmall),
                      const SizedBox(height: 8),
                      if (byMethod.isEmpty) const Text('Nothing yet.'),
                      for (final e in byMethod.entries)
                        Row(
                          children: [
                            Expanded(child: Text(gateSaleLabel(e.key))),
                            Text(formatPkr(e.value), style: context.text.titleSmall),
                          ],
                        ),
                      const Divider(),
                      Row(
                        children: [
                          const Expanded(child: Text('Total')),
                          Text(
                            formatPkr(byMethod.values.fold(0, (a, b) => a + b), freeLabel: 'Rs 0'),
                            style: context.text.titleLarge,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Text('Sales', style: context.text.headlineSmall),
                const SizedBox(height: 8),
                for (final t
                    in list.where((t) => t.sold || t.saleStatus == 'returned').toList()
                      ..sort((a, b) => (b.soldAt ?? DateTime(2000)).compareTo(a.soldAt ?? DateTime(2000))))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: TCard(
                      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${t.serial} · ${t.ticketType}',
                                  style: monoStyle(size: 13, weight: FontWeight.w600),
                                ),
                                Text(
                                  [
                                    if (t.saleStatus == 'comp')
                                      'Free pass'
                                    else if (t.saleStatus == 'returned')
                                      'Returned'
                                    else
                                      '${gateSaleLabel(t.method ?? 'cash')} · ${formatPkr(t.amountPaisa)}',
                                    if (t.promoCode != null) '${t.promoCode} · ${formatPkr(t.saleDiscountPaisa)} off',
                                    if (t.soldAt != null) formatShortDateTime(t.soldAt!),
                                  ].join(' · '),
                                  style: context.text.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          if (organizer && t.sold)
                            TextButton(
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await ref.read(deskRepositoryProvider).undo(eventId: eventId, serialNo: t.serialNo);
                                  messenger.showSnackBar(SnackBar(content: Text('${t.serial} is back in stock.')));
                                } on DeskFailure catch (e) {
                                  messenger.showSnackBar(SnackBar(content: Text(e.message)));
                                }
                                ref.invalidate(stockProvider(eventId));
                              },
                              child: const Text('Undo'),
                            )
                          else
                            Pill(t.saleStatus == 'returned' ? 'Returned' : 'Sold', tone: PillTone.neutral, dense: true),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _box(BuildContext context, String v, String l) => Expanded(
    child: TCard(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Text(v, style: context.text.titleLarge),
          Text(l, style: context.text.bodySmall),
        ],
      ),
    ),
  );
}
