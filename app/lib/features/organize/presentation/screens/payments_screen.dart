import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/appear.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/payments_repository.dart';

/// "14m", "3h", "2d": how long a payment has waited.
String waited(DateTime since, DateTime now) {
  final d = now.difference(since);
  if (d.inMinutes < 60) return '${d.inMinutes.clamp(0, 59)}m';
  if (d.inHours < 24) return '${d.inHours}h';
  return '${d.inDays}d';
}

/// PAY-06 payments to check (design 91): tabs, search, the queue button, and
/// one card per order. Possible duplicates (PAY-09) are marked red.
class PaymentsScreen extends ConsumerStatefulWidget {
  const PaymentsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  ConsumerState<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends ConsumerState<PaymentsScreen> {
  PayTab _tab = PayTab.review;
  String _query = '';
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    // New screenshots arrive while the list is open (the website refreshes every 45 s too).
    _auto = Timer.periodic(const Duration(seconds: 45), (_) {
      final id = ref.read(orgEventProvider((society: widget.society, event: widget.event))).value?.event.id;
      if (id != null && _tab == PayTab.review && mounted) _invalidate(id);
    });
  }

  @override
  void dispose() {
    _auto?.cancel();
    super.dispose();
  }

  void _invalidate(String eventId) {
    ref
      ..invalidate(paymentsProvider((eventId: eventId, tab: _tab)))
      ..invalidate(paymentCountsProvider(eventId));
  }

  void _openOrder(String orderId) =>
      context.push(AppRoutes.orgEvent(widget.society, widget.event, 'payments/$orderId'));

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(orgEventProvider((society: widget.society, event: widget.event)));
    final e = ev.value?.event;
    if (e == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Payments', center: true),
        body: ev.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open payments', body: actionError(ev.error!))
            : const SkeletonList(),
      );
    }
    final counts = ref.watch(paymentCountsProvider(e.id)).value;
    final list = ref.watch(paymentsProvider((eventId: e.id, tab: _tab)));
    final toCheck = counts?[PayTab.review] ?? 0;
    final orders = (list.value ?? const <PayOrder>[]).where((o) => _matches(o, _query)).toList();
    final now = DateTime.now();

    return Scaffold(
      appBar: TAppBar(
        title: 'Payments',
        subtitle: e.name,
        center: true,
        actions: [if (toCheck > 0) Pill('$toCheck to check', tone: PillTone.danger, dense: true)],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _invalidate(e.id);
          await ref.read(paymentsProvider((eventId: e.id, tab: _tab)).future).catchError((Object _) => <PayOrder>[]);
        },
        child: ListView(
          padding: const EdgeInsets.only(top: 14, bottom: 32),
          children: [
            ChipTabs(
              tabs: [
                for (final t in PayTab.values)
                  ChipTab(t == PayTab.waiting ? 'Waiting' : '${t.label}${counts == null ? '' : ' (${counts[t]})'}'),
              ],
              selected: _tab.index,
              onChanged: (i) => setState(() => _tab = PayTab.values[i]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'Search buyer, code TL-..., or TXN ID',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            if (_tab == PayTab.review && orders.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                  onPressed: () => _openOrder(orders.first.id),
                  icon: const Icon(Icons.bolt),
                  label: Text('Start checking queue (${orders.length})'),
                ),
              ),
            const SizedBox(height: 14),
            if (list.isLoading && list.value == null)
              const Padding(padding: EdgeInsets.symmetric(horizontal: 20), child: SkeletonList())
            else if (list.hasError && list.value == null)
              MessageView(
                icon: Icons.wifi_off_rounded,
                title: 'Could not load payments',
                body: actionError(list.error!, fallback: 'Check your connection and try again.'),
              )
            else if (orders.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 40),
                child: MessageView(
                  icon: Icons.check_circle_outline,
                  title: _query.isNotEmpty
                      ? 'No matches'
                      : _tab == PayTab.review
                      ? 'Nothing to check'
                      : 'No orders here',
                  body: _tab == PayTab.review && _query.isEmpty ? 'New payment screenshots appear here.' : null,
                ),
              )
            else
              for (final (i, o) in orders.indexed)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Appear(
                    index: i.clamp(0, 8),
                    child: _OrderCard(order: o, now: now, onTap: () => _openOrder(o.id)),
                  ),
                ),
            if ((list.value?.length ?? 0) >= 100)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Showing the first 100. Search to find others.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static bool _matches(PayOrder o, String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return true;
    return o.buyerName.toLowerCase().contains(s) ||
        o.refCode.toLowerCase().contains(s) ||
        (o.proof?.transactionId ?? '').toLowerCase().contains(s) ||
        o.buyerPhone.contains(s) ||
        (o.buyerEmail ?? '').toLowerCase().contains(s);
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.now, required this.onTap});
  final PayOrder order;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final o = order;
    final t = context.tokens;
    final dup = o.isDuplicate && o.toCheck;
    final sub = [
      if (o.teamName != null) 'Team ${o.teamName}' else o.itemsLabel,
      o.refCode,
      ?o.proof?.accountLabel,
    ].join(' · ');
    final (statusLabel, statusTone) = switch (o.status) {
      'approved' => ('Approved', PillTone.success),
      'rejected' => ('Rejected', PillTone.danger),
      'awaiting_payment' => ('Waiting', PillTone.neutral),
      _ => (waited(o.submittedAt ?? o.createdAt, now), PillTone.warning),
    };
    return TCard(
      onTap: onTap,
      borderColor: dup ? t.danger.withValues(alpha: 0.6) : null,
      borderWidth: dup ? 1.5 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(o.buyerName, style: context.text.titleMedium),
                    if (dup)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(color: t.danger, borderRadius: BorderRadius.circular(8)),
                        child: Text(
                          'Duplicate',
                          style: context.text.labelSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      )
                    else
                      Pill(statusLabel, tone: statusTone, dense: true),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  dup ? '$sub · ${waited(o.submittedAt ?? o.createdAt, now)} waiting' : sub,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatPkr(o.totalPaisa, freeLabel: 'Free'), style: context.text.titleMedium),
              if (o.toCheck) ...[
                const SizedBox(height: 6),
                Text(
                  dup ? 'Check' : 'Review',
                  style: context.text.labelMedium?.copyWith(
                    color: dup ? t.danger : t.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
