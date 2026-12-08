import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/ambassador_sheets.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// AMB-11 Promo codes (design 106): early bird, group deals, codes for one
/// university. A used code can only be turned off, so past orders stay right.
class PromoCodesScreen extends StatelessWidget {
  const PromoCodesScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context) => AmbassadorScaffold(
    society: society,
    event: event,
    title: 'Promo codes',
    actions: (context, data, key) => [
      if (data.editable)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton.icon(
            onPressed: () => showFormSheet<void>(context, PromoSheet(data: data, eventKey: key)),
            icon: const Icon(Icons.add),
            label: const Text('New'),
          ),
        ),
    ],
    builder: (context, data, key) => ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        const InfoBanner(
          icon: Icons.info_outline,
          title: 'A used code can only be turned off, so past orders stay accurate.',
        ),
        const SizedBox(height: 14),
        if (data.promos.isEmpty)
          TCard(
            child: Column(
              children: [
                Icon(Icons.sell_outlined, size: 36, color: context.colors.primary),
                const SizedBox(height: 8),
                Text('No promo codes yet', style: context.text.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Early bird, group deals (4 or more) or a code for one university.',
                  textAlign: TextAlign.center,
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                if (data.editable) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => showFormSheet<void>(context, PromoSheet(data: data, eventKey: key)),
                    child: const Text('Create a promo code'),
                  ),
                ],
              ],
            ),
          ),
        for (final p in data.promos) ...[
          _PromoCard(promo: p, data: data, eventKey: key),
          const SizedBox(height: 10),
        ],
      ],
    ),
  );
}

/// "32 / 50 uses · Early Bird · Min 4 tickets · Ends 15 Jan".
String promoSummary(PromoRow p, AmbassadorData data, DateTime now) => [
  p.maxUses != null ? '${p.uses} / ${p.maxUses} uses' : '${p.uses} uses',
  if (p.ticketTypeIds.isNotEmpty) p.ticketTypeIds.map(data.typeName).join(', '),
  if (p.minTickets > 1) 'Min ${p.minTickets} tickets',
  if (p.startsAt != null && p.startsAt!.isAfter(now)) 'From ${formatShortDateTime(p.startsAt!)}',
  if (p.endsAt != null) '${p.ended(now) ? 'Ended' : 'Ends'} ${formatShortDateTime(p.endsAt!)}',
  if (!p.active) 'Turned off',
].join(' · ');

class _PromoCard extends ConsumerStatefulWidget {
  const _PromoCard({required this.promo, required this.data, required this.eventKey});
  final PromoRow promo;
  final AmbassadorData data;
  final EventKey eventKey;

  @override
  ConsumerState<_PromoCard> createState() => _PromoCardState();
}

class _PromoCardState extends ConsumerState<_PromoCard> {
  bool _busy = false;

  Future<void> _run(String name, List<Object?> args) async {
    setState(() => _busy = true);
    await runAmbassadorAction(context, ref, widget.eventKey, name, args);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${widget.promo.code}?'),
        content: const Text('Nobody has used it yet, so it can go completely.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.tokens.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _run('promo.delete', [widget.data.org.slug, widget.promo.id]);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.promo;
    final now = DateTime.now();
    final editable = widget.data.editable;
    final label = discountLabel(p.discountType, p.discountValue) ?? '';
    return Opacity(
      opacity: p.active && !p.ended(now) ? 1 : 0.65,
      child: TCard(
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
                      Text(p.code, style: monoStyle(size: 16, weight: FontWeight.w800)),
                      Pill(label.replaceFirst(' each ticket', ''), tone: PillTone.brand, dense: true),
                      if (p.ended(now)) const Pill('Ended', dense: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    promoSummary(p, widget.data, now),
                    style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                  if (p.approved > 0)
                    Text(
                      '${formatPkr(p.discountPaisa, freeLabel: 'Rs 0')} given on ${p.approved} paid orders',
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  if (p.note?.isNotEmpty == true) Text(p.note!, style: context.text.bodySmall),
                  if (editable && !p.used) ...[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 4,
                      children: [
                        TextButton.icon(
                          style: TextButton.styleFrom(minimumSize: const Size(0, 34), padding: const EdgeInsets.symmetric(horizontal: 8)),
                          onPressed: _busy
                              ? null
                              : () => showFormSheet<void>(
                                  context,
                                  PromoSheet(data: widget.data, eventKey: widget.eventKey, promo: p),
                                ),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 34),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            foregroundColor: context.tokens.danger,
                          ),
                          onPressed: _busy ? null : _delete,
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (editable)
              Column(
                children: [
                  Switch(
                    value: p.active,
                    onChanged: _busy ? null : (v) => _run('promo.setActive', [widget.data.org.slug, p.id, v]),
                  ),
                  Text(p.active ? 'On' : 'Off', style: context.text.labelSmall),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// Create or edit a promo code (promo.save), the website's fields and checks.
class PromoSheet extends ConsumerStatefulWidget {
  const PromoSheet({super.key, required this.data, required this.eventKey, this.promo});
  final AmbassadorData data;
  final EventKey eventKey;
  final PromoRow? promo;

  @override
  ConsumerState<PromoSheet> createState() => _PromoSheetState();
}

class _PromoSheetState extends ConsumerState<PromoSheet> {
  late final PromoRow? _p = widget.promo;
  late final _code = TextEditingController(text: _p?.code ?? '');
  late String _type = _p?.discountType ?? 'percent';
  late final _value = TextEditingController(
    text: _p == null ? '' : (_p.discountType == 'fixed' ? rupeesInput(_p.discountValue) : '${_p.discountValue}'),
  );
  late final _max = TextEditingController(text: _p?.maxUses?.toString() ?? '');
  late final _min = TextEditingController(text: '${_p?.minTickets ?? 1}');
  late final _note = TextEditingController(text: _p?.note ?? '');
  late DateTime? _starts = _p?.startsAt;
  late DateTime? _ends = _p?.endsAt;
  late final Set<String> _types = {...?_p?.ticketTypeIds};
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_code, _value, _max, _min, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> _check() {
    final e = <String, String>{};
    if (!isValidCode(normalizeCode(_code.text))) e['code'] = 'Use 3 to 16 letters or digits';
    final v = _value.text.trim();
    if (_type == 'percent') {
      final n = int.tryParse(v);
      if (n == null || n < 1 || n > 100) e['discount_value'] = 'Whole percent, 1 to 100';
    } else if ((double.tryParse(v) ?? 0) <= 0) {
      e['discount_value'] = 'Rupees off each ticket';
    }
    final max = _max.text.trim();
    if (max.isNotEmpty && ((int.tryParse(max) ?? 0) < 1)) e['max_uses'] = 'Whole number';
    final min = int.tryParse(_min.text.trim().isEmpty ? '1' : _min.text.trim());
    if (min == null || min < 1 || min > 50) e['min_tickets'] = '1 to 50';
    if (_starts != null && _ends != null && !_ends!.isAfter(_starts!)) e['ends_at'] = 'Ends after it starts';
    return e;
  }

  Future<void> _save() async {
    final e = _check();
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      if (await runAmbassadorAction(
        context,
        ref,
        widget.eventKey,
        'promo.save',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {
          'id': _p?.id ?? '',
          'code': normalizeCode(_code.text)!,
          'discount_type': _type,
          'discount_value': _value.text.trim(),
          'max_uses': _max.text.trim(),
          'min_tickets': _min.text.trim().isEmpty ? '1' : _min.text.trim(),
          'starts_at': _starts == null ? '' : pktInputValue(_starts!),
          'ends_at': _ends == null ? '' : pktInputValue(_ends!),
          'note': _note.text.trim(),
          if (_p != null && !_p.active) 'active': 'off',
        },
        repeated: [for (final t in _types) ('ticket_type_ids', t)],
        throwFailure: true,
      )) {
        nav.pop();
      }
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final types = widget.data.ticketTypes;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_p == null ? 'New promo code' : 'Edit ${_p.code}', style: context.text.titleLarge),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        LabeledField(
          label: 'Code',
          controller: _code,
          hint: 'e.g. EARLYLUMS',
          mono: true,
          capitalization: TextCapitalization.characters,
          error: _errors['code'],
        ),
        const Padding(padding: EdgeInsets.only(bottom: 6), child: Text('Discount')),
        ChoiceRow<String>(
          options: const [('fixed', 'Rs off'), ('percent', '% off')],
          value: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: _type == 'fixed' ? 'Rupees off each ticket' : 'Percent off',
          controller: _value,
          hint: _type == 'fixed' ? 'e.g. 500' : 'e.g. 15',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          error: _errors['discount_value'],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Max uses',
                controller: _max,
                hint: 'No limit',
                keyboard: TextInputType.number,
                error: _errors['max_uses'],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LabeledField(
                label: 'Min tickets (group)',
                controller: _min,
                hint: '1',
                keyboard: TextInputType.number,
                error: _errors['min_tickets'],
              ),
            ),
          ],
        ),
        PktDateTimeField(
          label: 'Starts (optional)',
          value: _starts,
          optional: true,
          hint: 'Right away',
          onChanged: (v) => setState(() => _starts = v),
        ),
        PktDateTimeField(
          label: 'Ends (optional)',
          value: _ends,
          optional: true,
          hint: 'Until sales end',
          error: _errors['ends_at'],
          onChanged: (v) => setState(() => _ends = v),
        ),
        if (types.isNotEmpty) ...[
          Text('Ticket types', style: context.text.labelLarge),
          const SizedBox(height: 2),
          Text(
            _types.isEmpty ? 'Works on every ticket type.' : 'Works only on the chosen types.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in types)
                FilterChip(
                  label: Text(t.name),
                  selected: _types.contains(t.id),
                  onSelected: (on) => setState(() => on ? _types.add(t.id) : _types.remove(t.id)),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        LabeledField(label: 'Note (only for your team)', controller: _note, hint: 'e.g. For LUMS freshers'),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : (_p == null ? 'Create promo code' : 'Save promo code')),
        ),
      ],
    );
  }
}
