import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_quantity_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// Loading, error and pull to refresh for the paper ticket screens.
class PaperScaffold extends ConsumerStatefulWidget {
  const PaperScaffold({
    super.key,
    required this.society,
    required this.event,
    required this.title,
    required this.builder,
    this.actions,
  });
  final String society;
  final String event;
  final String title;
  final Widget Function(BuildContext context, PaperData data, EventKey key) builder;
  final List<Widget> Function(BuildContext context, PaperData data, EventKey key)? actions;

  @override
  ConsumerState<PaperScaffold> createState() => _PaperScaffoldState();
}

class _PaperScaffoldState extends ConsumerState<PaperScaffold> {
  late final AppLifecycleListener _life;
  EventKey get _key => (society: widget.society, event: widget.event);

  @override
  void initState() {
    super.initState();
    // Batches are made and designed on the website (inside the app); coming
    // back from it shows them.
    _life = AppLifecycleListener(onResume: () => ref.invalidate(paperDataProvider(_key)));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(paperDataProvider(_key));
    final data = async.value;
    if (data == null) {
      return Scaffold(
        appBar: TAppBar(title: widget.title, center: true),
        body: async.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not load', body: actionError(async.error!))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return Scaffold(
      appBar: TAppBar(
        title: widget.title,
        subtitle: data.event.name,
        center: true,
        actions: widget.actions?.call(context, data, _key) ?? const [],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(paperDataProvider(_key));
          await ref.read(paperDataProvider(_key).future);
        },
        child: widget.builder(context, data, _key),
      ),
    );
  }
}

/// PRT-10 Paper tickets (design 97): what was printed and sold, per ticket
/// type and per batch. New batches reuse a batch's design in the app; a new
/// design is made on the website's ticket editor.
class PaperTicketsScreen extends StatelessWidget {
  const PaperTicketsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => PaperScaffold(
    society: society,
    event: event,
    title: 'Paper tickets',
    actions: (context, data, key) => [
      if (data.canCreate)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton.icon(
            onPressed: () => showNewBatchSheet(context, data),
            icon: const Icon(Icons.add),
            label: const Text('New batch'),
          ),
        ),
    ],
    builder: (context, data, key) {
      final s = data.summary;
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      void open(String page) => context.push(AppRoutes.orgEvent(society, event, page));
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (data.createBlock != null && data.batches.isEmpty) ...[
            InfoBanner(title: data.createBlock!, icon: Icons.info_outline),
            const SizedBox(height: 14),
          ],
          _SalesCard(data: data, onOpen: () => open('print/sales')),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: StatTile(label: 'Sold', value: '${s.totals.sold + s.totals.comp}')),
              const SizedBox(width: 10),
              Expanded(child: StatTile(label: 'In stock', value: '${s.totals.inStock}')),
              const SizedBox(width: 10),
              Expanded(child: StatTile(label: 'Can still print', value: '${data.canStillPrint}')),
            ],
          ),
          const SizedBox(height: 22),
          if (data.batches.isEmpty) ...[
            const _HowItWorks(),
            if (data.canCreate) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => showNewBatchSheet(context, data),
                icon: const Icon(Icons.print_outlined),
                label: const Text('Create the first batch'),
              ),
            ],
          ] else ...[
            Text('By ticket type', style: context.text.titleMedium),
            const SizedBox(height: 10),
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Column(
                children: [
                  for (final (i, t) in data.types.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    _TypeRow(type: t, onTap: data.canCreate ? () => showNewBatchSheet(context, data, type: t) : null),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '"Can still print" is the total minus tickets sold online, waiting for payment, or printed. A voided paper ticket gives its place back.',
              style: muted,
            ),
            const SizedBox(height: 22),
            Text('Printed batches', style: context.text.titleMedium),
            const SizedBox(height: 10),
            for (final b in data.batches) ...[
              _BatchCard(data: data, batch: b, onTap: () => open('print/${b.id}')),
              const SizedBox(height: 10),
            ],
          ],
          const SizedBox(height: 12),
          TCard(
            onTap: () => context.push(AppRoutes.desk(data.event.id)),
            child: Row(
              children: [
                Icon(Icons.qr_code_scanner, color: context.colors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sell on this phone', style: context.text.titleSmall),
                      Text('Scan a paper ticket and mark it sold.', style: muted),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: context.colors.onSurfaceVariant),
              ],
            ),
          ),
        ],
      );
    },
  );
}

class _SalesCard extends StatelessWidget {
  const _SalesCard({required this.data, required this.onOpen});
  final PaperData data;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = data.summary;
    final faint = context.text.bodySmall?.copyWith(color: t.onNight.withValues(alpha: 0.8));
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: t.night, borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Paper sales & cash', style: context.text.labelMedium?.copyWith(color: t.onNight.withValues(alpha: 0.8))),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatPkr(s.totals.expected, freeLabel: 'Rs 0'),
              style: context.text.displaySmall?.copyWith(color: t.onNight, fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            [
              'Received ${formatPkr(s.totals.cash, freeLabel: 'Rs 0')}',
              if (s.outstanding > 0) '${formatPkr(s.outstanding)} still with sellers',
            ].join(' · '),
            style: faint,
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 42),
              foregroundColor: t.onNight,
              side: BorderSide(color: t.onNight.withValues(alpha: 0.4)),
            ),
            onPressed: onOpen,
            icon: const Icon(Icons.groups_outlined, size: 18),
            label: const Text('Sellers & cash'),
          ),
        ],
      ),
    );
  }
}

class _TypeRow extends StatelessWidget {
  const _TypeRow({required this.type, this.onTap});
  final PaperType type;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = type;
    final c = t.counts;
    return ListTile(
      onTap: onTap,
      title: Text(t.prefix == null ? t.name : '${t.name} (${t.prefix})', style: context.text.titleSmall),
      subtitle: Text(
        [
          formatPkr(t.pricePaisa, freeLabel: 'Free'),
          if (c.printed > 0) ...['${c.printed} printed', '${c.sold} sold', '${c.inStock} in stock'],
          '${t.remaining} can still print',
        ].join(' · '),
        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      trailing: Pill(
        t.stage,
        dense: true,
        tone: switch (t.stage) {
          'Active' => PillTone.success,
          'Ready' => PillTone.info,
          _ => PillTone.neutral,
        },
      ),
    );
  }
}

class _BatchCard extends StatelessWidget {
  const _BatchCard({required this.data, required this.batch, required this.onTap});
  final PaperData data;
  final PrintBatch batch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = batch;
    final c = data.countsOf(b.id);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.range, style: monoStyle(size: 14, weight: FontWeight.w700, color: context.colors.onSurface)),
                const SizedBox(height: 2),
                Text(
                  [
                    'Batch ${data.numberOf(b)}',
                    b.title,
                    if (b.title != b.typeName) b.typeName,
                    formatPkr(b.pricePaisa, freeLabel: 'Free'),
                  ].join(' · '),
                  style: muted,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill('${c.sold} sold', tone: PillTone.info, dense: true),
                    Pill('${c.inStock} in stock', tone: PillTone.success, dense: true),
                    if (c.used > 0) Pill('${c.used} used', dense: true),
                    if (c.voided > 0) Pill('${c.voided} voided', tone: PillTone.danger, dense: true),
                    Pill(
                      b.downloadCount > 0 ? 'PDF downloaded ${b.downloadCount}x' : 'PDF not downloaded',
                      tone: b.downloadCount > 0 ? PillTone.neutral : PillTone.warning,
                      dense: true,
                    ),
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: context.colors.onSurfaceVariant),
        ],
      ),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    Widget step(IconData icon, String title, String body) => Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: context.colors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: context.text.titleSmall),
                Text(body, style: muted),
              ],
            ),
          ),
        ],
      ),
    );
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sell paper tickets at the gate', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Every paper ticket gets its own QR code and number. A photocopied ticket only gets in once.',
            style: muted,
          ),
          step(Icons.print_outlined, 'Create', 'Pick the ticket, choose a design, check the words and say how many.'),
          step(Icons.qr_code_2, 'Print', 'Download the PDF (A4, A3 or press pages) and print it at actual size.'),
          step(
            Icons.qr_code_scanner,
            'Sell & scan',
            'Give tickets to sellers and track the cash here. Volunteers scan them at the gate. A lost ticket can be voided.',
          ),
        ],
      ),
    );
  }
}

/// New batch: the same design as an earlier batch of the ticket (made in the
/// app), or a new design on the website's ticket editor (D-140).
Future<void> showNewBatchSheet(BuildContext context, PaperData data, {PaperType? type}) {
  final reusable = [
    for (final t in data.types)
      if ((type == null || t.id == type.id) && data.latestBatchOf(t.id) != null) t,
  ];
  final web = '/org/${data.org.slug}/events/${data.event.slug}/print/new';
  return showFormSheet<void>(
    context,
    Builder(
      builder: (ctx) {
        final muted = ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('New paper batch', style: ctx.text.titleLarge),
            const SizedBox(height: 4),
            Text('Each ticket gets its own number and QR code.', style: muted),
            if (reusable.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Same design as before', style: ctx.text.titleSmall),
              const SizedBox(height: 6),
              for (final t in reusable)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TCard(
                    onTap: t.remaining > 0
                        ? () {
                            Navigator.pop(ctx);
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => PaperQuantityScreen(
                                  society: data.org.slug,
                                  event: data.event.slug,
                                  ticketTypeId: t.id,
                                  sourceBatchId: data.latestBatchOf(t.id)!.id,
                                ),
                              ),
                            );
                          }
                        : null,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${t.name} · ${formatPkr(t.pricePaisa, freeLabel: 'Free')}',
                                style: ctx.text.titleSmall,
                              ),
                              Text(
                                t.remaining > 0
                                    ? 'Like Batch ${data.numberOf(data.latestBatchOf(t.id)!)} · ${t.remaining} can still print'
                                    : 'No places left to print',
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                        if (t.remaining > 0) Icon(Icons.chevron_right, color: ctx.colors.onSurfaceVariant),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            Text('New design', style: ctx.text.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Pick a design for any ticket, change the words, colours and pictures, then choose how many. '
              'It opens the TickLO ticket editor inside the app; the new batch shows up here.',
              style: muted,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                openSite(web);
              },
              icon: const Icon(Icons.brush_outlined),
              label: const Text('Open the ticket editor'),
            ),
          ],
        );
      },
    ),
  );
}
