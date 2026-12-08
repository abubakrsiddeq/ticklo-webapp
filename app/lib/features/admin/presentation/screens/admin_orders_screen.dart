import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';

/// ADM-03 Order lookup: one box for an order id, TL reference, email, phone or
/// buyer name (the website's rules), newest first.
class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key, this.initialQuery = ''});
  final String initialQuery;

  @override
  ConsumerState<AdminOrdersScreen> createState() => _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  late final _q = TextEditingController(text: widget.initialQuery);
  late String _query = widget.initialQuery.trim();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  static String _kindLabel(OrderQueryKind k) => switch (k) {
    OrderQueryKind.id => 'Order id',
    OrderQueryKind.ref => 'Reference',
    OrderQueryKind.email => 'Email',
    OrderQueryKind.phone => 'Phone',
    OrderQueryKind.name => 'Buyer name',
  };

  @override
  Widget build(BuildContext context) => AdminGate(
    title: 'Orders',
    builder: (context) {
      final kind = classifyOrderQuery(_query);
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      return Scaffold(
        appBar: const TAppBar(title: 'Find an order', center: true),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: TextField(
                controller: _q,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'TL-1234, email, phone or name',
                  suffixIcon: _q.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            _q.clear();
                            _query = '';
                          }),
                        ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (v) => setState(() => _query = v.trim()),
              ),
            ),
            if (kind != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Searching by ${_kindLabel(kind.kind).toLowerCase()}', style: muted),
                ),
              ),
            Expanded(
              child: kind == null
                  ? const MessageView(
                      icon: Icons.receipt_long_outlined,
                      title: 'Look up any order',
                      body:
                          'Search by the TL reference on the ticket, the buyer\'s email or phone, their name, '
                          'or paste the order id.',
                    )
                  : AdminBody(
                      value: ref.watch(adminOrderSearchProvider(_query)),
                      onRefresh: () async {
                        ref.invalidate(adminOrderSearchProvider(_query));
                        await ref.read(adminOrderSearchProvider(_query).future);
                      },
                      builder: (rows) => rows.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 40),
                                MessageView(
                                  icon: Icons.search_off,
                                  title: 'No orders found',
                                  body: 'Check the spelling, or try the email or phone instead.',
                                ),
                              ],
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                              itemCount: rows.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 10),
                              itemBuilder: (_, i) => AdminOrderTile(order: rows[i]),
                            ),
                    ),
            ),
          ],
        ),
      );
    },
  );
}

/// One order row (search results, a user's orders, disputes).
class AdminOrderTile extends StatelessWidget {
  const AdminOrderTile({super.key, required this.order, this.trailing});
  final AdminOrderRow order;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      onTap: () => context.push(AppRoutes.adminItem('orders', o.id)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('TL-${o.refCode}', style: context.text.titleSmall),
                    const SizedBox(width: 8),
                    Text(formatPkr(o.totalPaisa, freeLabel: 'Free'), style: context.text.labelMedium),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [o.buyerName ?? 'No name', ?o.buyerEmail].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodyMedium,
                ),
                Text(
                  '${o.eventName ?? 'Event'} · ${o.ticketCount} ticket${o.ticketCount == 1 ? '' : 's'} · ${formatShortDateTime(o.createdAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    StatusChip(status: o.status),
                    if (o.refunded) const Pill('Refunded', tone: PillTone.info, dense: true),
                  ],
                ),
              ],
            ),
          ),
          trailing ?? const Icon(Icons.chevron_right),
        ],
      ),
    );
  }
}
