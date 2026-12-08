import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_tickets_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';
import 'package:ticklo/features/organize/presentation/widgets/paper_sheets.dart';
import 'package:url_launcher/url_launcher.dart';

/// D-041 Sellers & cash (design 102): who has which paper tickets, what they
/// sold and the money they handed over. TickLO never holds the money; this
/// is the society's own record (the website's Sales & cash page).
class PaperSalesScreen extends StatelessWidget {
  const PaperSalesScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => PaperScaffold(
    society: society,
    event: event,
    title: 'Sellers & cash',
    actions: (context, data, key) => [
      if (data.editable)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton.icon(
            onPressed: () => showFormSheet<void>(context, PaperSellerSheet(data: data, eventKey: key)),
            icon: const Icon(Icons.add),
            label: const Text('Add seller'),
          ),
        ),
    ],
    builder: (context, data, key) {
      final s = data.summary;
      final t = s.totals;
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (data.batches.isEmpty)
            TCard(
              child: Text(
                'No printed tickets yet. Create a batch first, then track sellers, sales and cash here.',
                style: context.text.bodyMedium,
              ),
            )
          else ...[
            _Hisaab(summary: s),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: StatTile(label: 'Free passes', value: '${t.comp}'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(label: 'In stock', value: '${t.inStock}', sub: 'still hold a place'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: StatTile(label: 'Returned / voided', value: '${t.returned} / ${t.voided}'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatTile(label: 'Found at the gate', value: '${t.soldAtGate}', sub: 'counted as sold'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (data.editable)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: () => showFormSheet<void>(
                      context,
                      RangeSheet(data: data, eventKey: key, allowAssign: !data.sharedPrintStock),
                    ),
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Update tickets'),
                  ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => _csv(data),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('CSV'),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _SharedStockSetting(data: data, eventKey: key),
            const SizedBox(height: 12),
            _SellOnPhone(data: data),
            const SizedBox(height: 22),
            Text('Sellers', style: context.text.titleMedium),
            Text('Same people as on Ambassadors; their online link sales and rank are there.', style: muted),
            const SizedBox(height: 10),
            if (s.sellers.isEmpty)
              TCard(
                child: Text(
                  'No sellers yet. Add the people who sell your paper tickets, then give them serial ranges.',
                  style: context.text.bodyMedium,
                ),
              )
            else
              for (final a in s.sellers) ...[
                _SellerCard(data: data, eventKey: key, account: a),
                const SizedBox(height: 10),
              ],
            const SizedBox(height: 12),
            Text('By ticket type', style: context.text.titleMedium),
            const SizedBox(height: 10),
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  for (final (i, x) in s.byType.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      title: Text(
                        '${x.name} · ${formatPkr(x.price, freeLabel: 'Free')}',
                        style: context.text.titleSmall,
                      ),
                      subtitle: Text(
                        '${x.printed} printed · ${x.sold} sold · ${x.comp} free · ${x.inStock} unsold',
                        style: muted,
                      ),
                      trailing: Text(formatPkr(x.revenue, freeLabel: 'Rs 0'), style: context.text.titleSmall),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 22),
            Text('Money received', style: context.text.titleMedium),
            const SizedBox(height: 10),
            if (data.cash.isEmpty)
              Text('No money recorded yet. Use "Record cash" on a seller.', style: muted)
            else
              TCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, e) in data.cash.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _CashRow(data: data, eventKey: key, entry: e),
                    ],
                  ],
                ),
              ),
          ],
        ],
      );
    },
  );

  static Future<void> _csv(PaperData data) => SharePlus.instance.share(
    ShareParams(
      files: [
        XFile.fromData(
          utf8.encode(paperSalesCsv(data.summary, data.cash)),
          name: '${data.event.slug}-printed-sales.csv',
          mimeType: 'text/csv',
        ),
      ],
      subject: '${data.event.name} paper sales',
    ),
  );
}

/// The money summary at the top (design 102).
class _Hisaab extends StatelessWidget {
  const _Hisaab({required this.summary});
  final SalesSummary summary;

  @override
  Widget build(BuildContext context) {
    final tk = context.tokens;
    final s = summary;
    final t = s.totals;
    final faint = context.text.bodyMedium?.copyWith(color: tk.onNight.withValues(alpha: 0.85));
    final strong = context.text.titleSmall?.copyWith(color: tk.onNight, fontWeight: FontWeight.w700);
    Widget line(String label, String value, {Color? color, bool bold = false}) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: bold ? strong : faint)),
          Text(value, style: (bold ? strong : faint)?.copyWith(color: color)),
        ],
      ),
    );
    final diff = t.difference;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: tk.night, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Expected from sales (${t.sold})',
            style: context.text.labelMedium?.copyWith(color: tk.onNight.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatPkr(t.expected, freeLabel: 'Rs 0'),
              style: context.text.displaySmall?.copyWith(color: tk.onNight, fontWeight: FontWeight.w800),
            ),
          ),
          const SizedBox(height: 6),
          line('Cash received', formatPkr(t.cash, freeLabel: 'Rs 0')),
          if (diff < 0)
            line('Difference due', formatPkr(-diff), color: tk.nightAccent)
          else if (diff > 0)
            line('More received than sold', '+${formatPkr(diff)}')
          else
            line('Difference', 'Rs 0'),
          if (s.printingCost > 0) line('Printing cost', '- ${formatPkr(s.printingCost)}'),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Divider(height: 1, color: tk.onNight.withValues(alpha: 0.2)),
          ),
          line(
            'Net paper revenue',
            s.net < 0 ? '- ${formatPkr(-s.net)}' : formatPkr(s.net, freeLabel: 'Rs 0'),
            bold: true,
          ),
        ],
      ),
    );
  }
}

class _SharedStockSetting extends ConsumerStatefulWidget {
  const _SharedStockSetting({required this.data, required this.eventKey});
  final PaperData data;
  final EventKey eventKey;

  @override
  ConsumerState<_SharedStockSetting> createState() => _SharedStockSettingState();
}

class _SharedStockSettingState extends ConsumerState<_SharedStockSetting> {
  bool _busy = false;

  Future<void> _save(bool shared) async {
    setState(() => _busy = true);
    try {
      await runPaperAction(
        context,
        ref,
        widget.eventKey,
        'print.sharedStock',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {'shared': shared ? 'on' : ''},
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TCard(
    child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: widget.data.sharedPrintStock,
      onChanged: widget.data.editable && !_busy ? _save : null,
      title: Text('Let every seller sell any ticket', style: context.text.titleSmall),
      subtitle: Text(
        widget.data.sharedPrintStock
            ? 'All active sellers can sell any unsold ticket; each sale is credited to the seller who records it. Turning this off leaves unsold tickets with the organizer, ready to assign again.'
            : 'Each seller only sells their assigned serials. Turn this on to return unsold tickets to the organizer and let every active seller sell them without fixed ranges.',
      ),
    ),
  );
}

class _SellOnPhone extends StatelessWidget {
  const _SellOnPhone({required this.data});
  final PaperData data;

  @override
  Widget build(BuildContext context) {
    final url = data.sellUrl.toString();
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.smartphone, color: context.colors.primary),
              const SizedBox(width: 10),
              Expanded(child: Text('Sell on the phone', style: context.text.titleMedium)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Sellers in your team open this link, scan a ticket\'s QR and tap Cash, JazzCash or EasyPaisa. The sale shows up here at once. '
            'Tickets scanned at the gate without a sale are counted as sold.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
            child: Text(
              url.replaceFirst(RegExp('^https?://'), ''),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: monoStyle(size: 12, color: context.colors.onSurface),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              CopyChip(value: url, label: 'Copy link'),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => context.push(AppRoutes.desk(data.event.id)),
                icon: const Icon(Icons.qr_code_scanner, size: 18),
                label: const Text('Open Sell screen'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SellerCard extends ConsumerWidget {
  const _SellerCard({required this.data, required this.eventKey, required this.account});
  final PaperData data;
  final EventKey eventKey;
  final SellerAccount account;

  Future<void> _settle(BuildContext context, WidgetRef ref) async {
    final a = account;
    final ok = await confirmPaper(
      context,
      title: a.settled ? 'Reopen ${a.name}\'s account?' : 'Close ${a.name}\'s account?',
      body: a.settled
          ? 'You can then change its tickets and money again.'
          : a.difference < 0
          ? 'This seller still owes ${formatPkr(-a.difference)}. Close the account anyway? It will be locked.'
          : 'Tickets and money can\'t change until you reopen it.',
      yes: a.settled ? 'Reopen' : 'Close account',
    );
    if (ok != true || !context.mounted) return;
    await runPaperAction(context, ref, eventKey, 'print.settleSeller', [data.org.slug, a.id, !a.settled]);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = account;
    final seller = data.sellers.where((s) => s.id == a.id).firstOrNull;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final diff = a.difference;
    final (diffLabel, diffTone) = diff < 0
        ? ('${formatPkr(-diff)} due', PillTone.danger)
        : diff > 0
        ? ('+${formatPkr(diff)} extra', PillTone.info)
        : ('Rs 0 difference', PillTone.success);
    final who = [
      if (!a.isOrganizer) a.userId != null ? 'Team member' : 'Outside',
      if (a.phone != null) formatPhone(a.phone),
      a.ranges.isEmpty ? 'No tickets right now' : a.ranges,
    ].join(' · ');
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a.name, style: context.text.titleSmall),
                    Text(who, style: muted),
                  ],
                ),
              ),
              if (a.settled) const Pill('Settled', icon: Icons.lock_outline, dense: true),
              if (seller != null && data.editable)
                IconButton(
                  tooltip: 'Edit ${a.name}',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => showFormSheet<void>(
                    context,
                    PaperSellerSheet(data: data, eventKey: eventKey, seller: seller, account: a),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _Num('Sold', a.sold),
              _Num('Free', a.comp),
              _Num('Returned', a.returned),
              _Num('In stock', a.inStock),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Received: ${formatPkr(a.cash, freeLabel: 'Rs 0')} of ${formatPkr(a.expected, freeLabel: 'Rs 0')}',
                  style: context.text.bodyMedium,
                ),
              ),
              Pill(diffLabel, tone: diffTone, dense: true),
            ],
          ),
          if (a.byMethod.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              [
                for (final m in a.byMethod) '${methodLabel(m.method == 'unknown' ? null : m.method)} ${m.count}',
                if (a.used + a.noShow > 0) 'came in ${a.used} / not yet ${a.noShow}',
              ].join(' · '),
              style: muted,
            ),
          ],
          if (a.changedAfterSettle) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.warning_amber_rounded, size: 16, color: context.tokens.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Tickets were scanned after this account was closed. Reopen and check it.',
                    style: context.text.bodySmall?.copyWith(color: context.tokens.warning),
                  ),
                ),
              ],
            ),
          ],
          if (data.editable) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (!a.settled)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => showFormSheet<void>(
                      context,
                      RangeSheet(data: data, eventKey: eventKey, action: 'sell', sellerId: a.id),
                    ),
                    child: const Text('Mark range sold/free'),
                  ),
                if (!a.settled)
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () =>
                        showFormSheet<void>(context, CashSheet(data: data, eventKey: eventKey, account: a)),
                    child: const Text('Record cash'),
                  ),
                if (!a.isOrganizer)
                  TextButton.icon(
                    style: TextButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => _settle(context, ref),
                    icon: Icon(a.settled ? Icons.lock_open : Icons.lock_outline, size: 18),
                    label: Text(a.settled ? 'Reopen account' : 'Close account'),
                  ),
                if (a.userId != null)
                  TextButton.icon(
                    style: TextButton.styleFrom(minimumSize: const Size(0, 40)),
                    onPressed: () => launchUrl(
                      sellerWhatsApp(
                        name: a.name,
                        phone: a.phone,
                        eventName: data.event.name,
                        sellUrl: data.sellUrl.toString(),
                      ),
                      mode: LaunchMode.externalApplication,
                    ),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: const Text('Send link on WhatsApp'),
                  ),
              ],
            ),
          ],
          if (a.settledAt != null) ...[
            const SizedBox(height: 6),
            Text('Closed ${formatShortDateTime(a.settledAt!)}', style: muted),
          ],
        ],
      ),
    );
  }
}

class _Num extends StatelessWidget {
  const _Num(this.label, this.value);
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text('$value', style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text(label, style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant)),
      ],
    ),
  );
}

class _CashRow extends ConsumerWidget {
  const _CashRow({required this.data, required this.eventKey, required this.entry});
  final PaperData data;
  final EventKey eventKey;
  final CashEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final locked = data.sellerSettled(e.sellerId);
    return ListTile(
      title: Text(data.sellerName(e.sellerId), style: context.text.titleSmall),
      subtitle: Text(
        [methodLabel(e.method), if (e.note?.isNotEmpty == true) e.note!, formatShortDateTime(e.createdAt)].join(' · '),
        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            e.amountPaisa < 0 ? '- ${formatPkr(-e.amountPaisa)}' : formatPkr(e.amountPaisa),
            style: context.text.titleSmall?.copyWith(color: e.amountPaisa < 0 ? context.tokens.danger : null),
          ),
          if (data.editable && !locked)
            IconButton(
              tooltip: 'Delete entry',
              icon: const Icon(Icons.delete_outline, size: 20),
              onPressed: () async {
                final ok = await confirmPaper(
                  context,
                  title: 'Delete this money entry?',
                  body: 'The seller\'s difference changes back.',
                  yes: 'Delete',
                  danger: true,
                );
                if (ok == true && context.mounted) {
                  await runPaperAction(context, ref, eventKey, 'print.deleteCash', [data.org.slug, e.id]);
                }
              },
            ),
        ],
      ),
    );
  }
}
