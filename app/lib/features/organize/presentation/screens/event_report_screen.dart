import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/domain/report_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_accounts_screen.dart' show accountIcon;
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// ORG-12 Event report (design 108): money collected, tickets, payment
/// accounts, ticket types, orders, paper tickets, ambassadors and sessions.
/// CSV is made on the phone (the website's columns); PDF opens the website's
/// printable report.
class EventReportScreen extends ConsumerWidget {
  const EventReportScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final hubAsync = ref.watch(eventHubProvider(key));
    final hub = hubAsync.value;
    final reportAsync = hub == null ? null : ref.watch(eventReportProvider(hub.event.id));
    final report = reportAsync?.value;
    final error = hubAsync.error ?? reportAsync?.error;
    if (hub == null || report == null) {
      return Scaffold(
        appBar: TAppBar(title: 'Report', subtitle: hub?.event.name, center: true),
        body: error != null
            ? MessageView(icon: Icons.error_outline, title: 'Could not load the report', body: actionError(error))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return Scaffold(
      appBar: TAppBar(title: 'Report', subtitle: hub.event.name, center: true),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(eventHubProvider(key));
          ref.invalidate(eventReportProvider(hub.event.id));
          await ref.read(eventReportProvider(hub.event.id).future);
        },
        child: ReportBody(hub: hub, report: report, society: society, event: event),
      ),
    );
  }
}

class ReportBody extends StatelessWidget {
  const ReportBody({super.key, required this.hub, required this.report, required this.society, required this.event});
  final EventHub hub;
  final ReportData report;
  final String society;
  final String event;

  Future<void> _csv(BuildContext context) async {
    final bytes = utf8.encode(reportCsv(report));
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, name: '${hub.event.slug}-report.csv', mimeType: 'text/csv')],
        subject: '${hub.event.name} report',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = hub.stats;
    final r = report;
    final paper = s.printedTickets > 0;
    final gross = r.totalPaisa + s.printedCashPaisa;
    final net = gross - r.printingCostPaisa;
    final tickets = r.tickets + s.printedSold;
    final t = context.tokens;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => openSite('/org/$society/events/$event/report'),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('Export PDF'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: r.orders.isEmpty ? null : () => _csv(context),
                icon: const Icon(Icons.table_view_outlined, size: 18),
                label: const Text('Export CSV'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        MoneyCard(
          label: r.printingCostPaisa > 0 ? 'Net after printing cost' : 'Collected',
          paisa: r.printingCostPaisa > 0 ? net : gross,
          badge: '$tickets ${tickets == 1 ? 'ticket' : 'tickets'}',
          sub: [
            if (r.printingCostPaisa > 0) 'Gross ${formatPkr(gross, freeLabel: 'Rs 0')}',
            if (r.printingCostPaisa > 0) 'Printing ${formatPkr(r.printingCostPaisa)}',
            if (paper && r.printingCostPaisa == 0)
              'Online ${formatPkr(r.totalPaisa, freeLabel: 'Rs 0')} · Paper ${formatPkr(s.printedCashPaisa, freeLabel: 'Rs 0')}',
            'Checked in ${s.checkedIn} / ${s.sold}',
          ].join(' · '),
        ),
        const SizedBox(height: 18),
        _Section(
          title: 'By payment account',
          children: [
            if (r.byAccount.isEmpty && !paper) Text('No approved orders yet.', style: muted),
            for (final a in r.byAccount)
              _Line(
                icon: _iconFor(a.kind),
                title: a.name,
                sub: '${a.count} ${a.count == 1 ? 'order' : 'orders'}',
                value: formatPkr(a.amountPaisa, freeLabel: 'Rs 0'),
              ),
            if (paper)
              _Line(
                icon: Icons.storefront_outlined,
                title: 'Paper desk cash',
                sub: '${s.printedSold} paper tickets',
                value: formatPkr(s.printedCashPaisa, freeLabel: 'Rs 0'),
              ),
          ],
        ),
        _Section(
          title: 'By ticket type',
          children: [
            if (r.byType.isEmpty) Text('No tickets sold online yet.', style: muted),
            for (final x in r.byType)
              _Line(
                title: '${x.name} (${x.count})',
                value: formatPkr(x.amountPaisa, freeLabel: 'Free'),
              ),
            if (r.discountPaisa > 0)
              _Line(
                title: 'Discounts (promo and ambassador codes)',
                value: '-${formatPkr(r.discountPaisa)}',
                valueColor: t.danger,
              ),
          ],
        ),
        _Section(
          title: 'Orders',
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill('${r.orders.length} approved', tone: PillTone.success),
                Pill('${s.pendingReview} to check', tone: s.pendingReview > 0 ? PillTone.warning : PillTone.neutral),
                Pill('${r.rejected} rejected', tone: r.rejected > 0 ? PillTone.danger : PillTone.neutral),
                Pill('${r.freeOrders} free', tone: PillTone.info),
              ],
            ),
          ],
        ),
        if (paper)
          _Section(
            title: 'Paper tickets',
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pill('${s.printedTickets} printed'),
                  Pill('${s.printedSold} sold', tone: PillTone.success),
                  if (s.printedComp > 0) Pill('${s.printedComp} free passes', tone: PillTone.info),
                ],
              ),
              const SizedBox(height: 8),
              _Line(
                title: 'Sales value',
                value: formatPkr(s.printedRevenuePaisa, freeLabel: 'Rs 0'),
              ),
              _Line(
                title: 'Money received',
                value: formatPkr(s.printedCashPaisa, freeLabel: 'Rs 0'),
              ),
              if (r.printingCostPaisa > 0) _Line(title: 'Printing cost', value: formatPkr(r.printingCostPaisa)),
            ],
          ),
        if (r.ambassadorCount > 0 || r.promoOrders > 0)
          _Section(
            title: 'Ambassadors & promo codes',
            children: [
              if (r.ambassadorCount > 0) ...[
                _Line(
                  icon: Icons.campaign_outlined,
                  title: 'Ambassador tickets (${r.ambassadorCount})',
                  sub: '${r.ambassadorTickets} tickets · ${formatPkr(r.ambassadorRevenuePaisa, freeLabel: 'Rs 0')}',
                ),
                _Line(
                  icon: Icons.emoji_events_outlined,
                  title: 'Rewards earned / due',
                  sub:
                      '${formatPkr(r.rewardPaisa, freeLabel: 'Rs 0')} / ${formatPkr(r.rewardDuePaisa, freeLabel: 'Rs 0')}',
                ),
              ],
              if (r.promoOrders > 0)
                _Line(
                  icon: Icons.sell_outlined,
                  title: 'Promo codes used (${r.promoOrders})',
                  sub: '${formatPkr(r.promoDiscountPaisa, freeLabel: 'Rs 0')} discounted',
                ),
            ],
          ),
        if (hub.sessions.isNotEmpty)
          _Section(
            title: 'Per-session numbers',
            children: [
              for (final x in hub.sessions)
                _Line(
                  title: '${kindEmoji(x.kind)} ${x.name}',
                  sub: formatShortDateTime(x.startsAt),
                  value: x.kind == 'competition'
                      ? '${x.teamsPaid} teams'
                      : (x.capacity > 0 ? '${x.checkedIn} / ${x.capacity} in' : '${x.checkedIn} in'),
                ),
            ],
          ),
      ],
    );
  }

  static IconData _iconFor(String? kind) => switch (kind) {
    'free' => Icons.card_giftcard_outlined,
    'unknown' || null => Icons.help_outline,
    final k => accountIcon(k),
  };
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: context.text.titleMedium),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.title, this.sub, this.value, this.icon, this.valueColor});
  final String title;
  final String? sub;
  final String? value;
  final IconData? icon;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 20, color: context.colors.primary), const SizedBox(width: 10)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              if (sub != null)
                Text(sub!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
            ],
          ),
        ),
        if (value != null) ...[
          const SizedBox(width: 10),
          Text(
            value!,
            style: context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: valueColor),
          ),
        ],
      ],
    ),
  );
}
