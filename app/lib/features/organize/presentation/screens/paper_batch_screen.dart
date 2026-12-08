import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/paper_quantity_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/paper_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// PRT-06 / PRT-07 / PRT-08 one printed batch (design 101): its tickets with
/// buyer and check-in, batch settings and voiding lost tickets. The PDF and
/// the design editor are the website's (they draw the exact printed ticket).
class PaperBatchScreen extends ConsumerStatefulWidget {
  const PaperBatchScreen({super.key, required this.society, required this.event, required this.batchId});
  final String society;
  final String event;
  final String batchId;

  @override
  ConsumerState<PaperBatchScreen> createState() => _PaperBatchScreenState();
}

class _PaperBatchScreenState extends ConsumerState<PaperBatchScreen> {
  static const _shown = 300;
  late final AppLifecycleListener _life;
  PaperFilter _filter = PaperFilter.all;
  String _q = '';

  BatchKey get _key => (society: widget.society, event: widget.event, batch: widget.batchId);
  String get _web => '/org/${widget.society}/events/${widget.event}/print/${widget.batchId}';

  @override
  void initState() {
    super.initState();
    // The PDF download count and a new design are saved on the website.
    _life = AppLifecycleListener(onResume: () => ref.invalidate(paperBatchProvider(_key)));
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(paperBatchProvider(_key));
    final data = async.value;
    if (data == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Batch', center: true),
        body: async.hasError || async.hasValue
            ? MessageView(
                icon: Icons.error_outline,
                title: async.hasError ? 'Could not load' : 'Batch not found',
                body: async.hasError ? actionError(async.error!) : 'It may belong to another event.',
              )
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    final b = data.batch;
    final needle = _q.trim().toLowerCase();
    final rows = data.tickets
        .where(
          (t) =>
              t.matches(_filter) &&
              (needle.isEmpty ||
                  t.serial.toLowerCase().contains(needle) ||
                  (t.buyer ?? '').toLowerCase().contains(needle) ||
                  (t.phone ?? '').contains(needle)),
        )
        .toList();
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Scaffold(
      appBar: TAppBar(title: '${b.title} (${b.prefix})', subtitle: b.range, center: true),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(paperBatchProvider(_key));
          await ref.read(paperBatchProvider(_key).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              [
                '${b.quantity} x ${b.typeName}',
                formatPkr(b.pricePaisa, freeLabel: 'Free'),
                'created ${formatShortDateTime(b.createdAt)}',
              ].join(' · '),
              style: muted,
            ),
            const SizedBox(height: 4),
            Text(
              b.downloadCount > 0
                  ? 'PDF downloaded ${b.downloadCount}x (last ${formatShortDateTime(b.lastDownloadedAt ?? b.createdAt)})'
                  : 'PDF not downloaded yet',
              style: context.text.bodySmall?.copyWith(
                color: b.downloadCount > 0 ? context.colors.onSurfaceVariant : context.tokens.warning,
                fontWeight: b.downloadCount > 0 ? null : FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (data.editable)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                    onPressed: () => openSite('$_web/design'),
                    icon: const Icon(Icons.brush_outlined, size: 18),
                    label: const Text('Edit design (same QRs)'),
                  ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: data.printable > 0 ? () => openSite(_web) : null,
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                  label: const Text('Download PDF'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'The PDF (A4, A3 or press pages) and the design editor open on the TickLO website inside the app. Each download is logged.',
              style: muted,
            ),
            if (data.editable && data.event.status == 'published' && data.event.endsAt.isAfter(DateTime.now())) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PaperQuantityScreen(
                        society: widget.society,
                        event: widget.event,
                        ticketTypeId: b.ticketTypeId,
                        sourceBatchId: b.id,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Print more with this design'),
                ),
              ),
            ],
            const SizedBox(height: 12),
            ChipTabs(
              padding: EdgeInsets.zero,
              tabs: [for (final f in PaperFilter.values) ChipTab('${f.label} (${data.count(f)})')],
              selected: _filter.index,
              onChanged: (i) => setState(() => _filter = PaperFilter.values[i]),
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Serial, buyer name or phone',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
            const SizedBox(height: 10),
            if (rows.isEmpty)
              TCard(child: Text('No tickets match.', style: context.text.bodyMedium))
            else
              TCard(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, t) in rows.take(_shown).indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _TicketRow(
                        ticket: t,
                        onTap: data.editable && t.status != 'cancelled'
                            ? () => showFormSheet<void>(context, BuyerSheet(data: data, ticket: t))
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            if (rows.length > _shown) ...[
              const SizedBox(height: 6),
              Text('Showing the first $_shown. Search to find others.', style: muted, textAlign: TextAlign.center),
            ],
            if (data.editable) ...[
              const SizedBox(height: 22),
              _BatchOptions(data: data),
              const SizedBox(height: 16),
              _VoidRange(data: data),
            ],
          ],
        ),
      ),
    );
  }
}

class _TicketRow extends StatelessWidget {
  const _TicketRow({required this.ticket, this.onTap});
  final PaperTicket ticket;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final who = [t.buyer ?? (t.sold ? 'No name' : null), if (t.phone != null) formatPhone(t.phone)].whereType<String>();
    final line = t.used
        ? [...who, 'Checked in ${formatTime(t.checkedInAt!)}${t.checkedInBy == null ? '' : ' by ${t.checkedInBy}'}']
        : t.returned || t.voided
        ? [if (t.seller != null) 'Was with ${t.seller}']
        : t.sold
        ? [...who, t.sale]
        : [t.seller == null ? 'Unassigned' : 'With ${t.seller}'];
    final tone = switch (t.stateLabel) {
      'Used' => PillTone.neutral,
      'Sold' || 'Free' => PillTone.success,
      'Voided' || 'Returned' => PillTone.danger,
      _ => PillTone.info,
    };
    return ListTile(
      onTap: onTap,
      dense: true,
      title: Text(t.serial, style: monoStyle(size: 14, weight: FontWeight.w700, color: context.colors.onSurface)),
      subtitle: line.isEmpty
          ? null
          : Text(
              line.join(' · '),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
      trailing: Pill(t.stateLabel, tone: tone, dense: true),
    );
  }
}

/// "Valid only after sale" and the printing cost (print.batchOptions).
class _BatchOptions extends ConsumerStatefulWidget {
  const _BatchOptions({required this.data});
  final PaperBatchData data;

  @override
  ConsumerState<_BatchOptions> createState() => _BatchOptionsState();
}

class _BatchOptionsState extends ConsumerState<_BatchOptions> {
  late bool _requireSale = widget.data.batch.requireSale;
  late final _cost = TextEditingController(
    text: widget.data.batch.printingCostPaisa > 0 ? rupeesInput(widget.data.batch.printingCostPaisa) : '',
  );
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _cost.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _cost.text.trim().replaceAll(',', '');
    if (raw.isNotEmpty && (double.tryParse(raw) ?? -1) < 0) {
      setState(() => _error = 'Enter the printing cost in rupees');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final d = widget.data;
    try {
      await runPaperAction(
        context,
        ref,
        (society: d.org.slug, event: d.event.slug),
        'print.batchOptions',
        [d.org.slug, d.batch.id, OrgActions.form],
        form: {if (_requireSale) 'requireSale': 'on', 'printingCost': raw},
        throwFailure: true,
      );
    } on ActionFailure catch (x) {
      setState(() => _error = x.fieldErrors['printingCost'] ?? x.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Batch settings', style: context.text.titleMedium),
        Text(
          'Sellers, sales and money are on Sellers & cash.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _requireSale,
          onChanged: (v) => setState(() => _requireSale = v),
          title: Text('Valid only after sale', style: context.text.titleSmall),
          subtitle: const Text(
            'The gate refuses a ticket of this batch until a seller marks it sold. Stolen or lost stock becomes worthless. Sellers need internet to mark each sale.',
          ),
        ),
        const SizedBox(height: 8),
        LabeledField(
          label: 'Printing cost of this batch (optional)',
          controller: _cost,
          prefix: 'Rs ',
          hint: '3000',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          helper: 'Shown on Sellers & cash and the report, so you see the net amount.',
          error: _error,
        ),
        OutlinedButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save settings')),
      ],
    ),
  );
}

/// PRT-07: void lost or stolen tickets by serial range (print.void).
class _VoidRange extends ConsumerStatefulWidget {
  const _VoidRange({required this.data});
  final PaperBatchData data;

  @override
  ConsumerState<_VoidRange> createState() => _VoidRangeState();
}

class _VoidRangeState extends ConsumerState<_VoidRange> {
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _reason = TextEditingController();
  Map<String, String> _errors = const {};
  bool _busy = false;

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _void() async {
    final b = widget.data.batch;
    final from = parseSerial(_from.text);
    final to = parseSerial(_to.text) ?? from;
    final e = <String, String>{
      if (from == null) 'from': 'Enter a serial number',
      if (from != null && to != null && to < from) 'to': 'Must be the same or after "From"',
      if (_reason.text.trim().length < 3) 'reason': 'Please give a reason',
    };
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    final label = from == to ? serialLabel(b.prefix, from!) : '${serialLabel(b.prefix, from!)} to ${serialLabel(b.prefix, to!)}';
    final ok = await confirmPaper(
      context,
      title: 'Void $label?',
      body: 'This cannot be undone. They will not get in, and their places go back on sale.',
      yes: 'Void',
      danger: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final d = widget.data;
    try {
      if (await runPaperAction(
        context,
        ref,
        (society: d.org.slug, event: d.event.slug),
        'print.void',
        [d.org.slug, b.id, OrgActions.form],
        form: {'from': '$from', 'to': '$to', 'reason': _reason.text.trim()},
        throwFailure: true,
      )) {
        _from.clear();
        _to.clear();
        _reason.clear();
      }
    } on ActionFailure catch (x) {
      setState(() => _errors = {...x.fieldErrors, if (x.fieldErrors.isEmpty) 'reason': x.message});
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.data.batch;
    final digits = [FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9-]'))];
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Lost or stolen tickets?', style: context.text.titleMedium),
          Text(
            'Void them so they can\'t be used. Scanning a voided ticket shows "Invalid, cancelled", and its place goes back on sale.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: 'From',
                  controller: _from,
                  mono: true,
                  hint: b.firstLabel,
                  formatters: digits,
                  capitalization: TextCapitalization.characters,
                  error: _errors['from'],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LabeledField(
                  label: 'To (optional)',
                  controller: _to,
                  mono: true,
                  hint: b.lastLabel,
                  formatters: digits,
                  capitalization: TextCapitalization.characters,
                  error: _errors['to'],
                ),
              ),
            ],
          ),
          LabeledField(
            label: 'Reason',
            controller: _reason,
            hint: 'e.g. Torn during cutting',
            helper: 'Saved in the log.',
            error: _errors['reason'],
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: context.tokens.danger),
            onPressed: _busy ? null : _void,
            child: Text(_busy ? 'Voiding...' : 'Void serial range'),
          ),
        ],
      ),
    );
  }
}
