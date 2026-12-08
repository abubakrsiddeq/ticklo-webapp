import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/print_repository.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// Runs a paper ticket action (D-133 bridge) and reloads the paper screens.
/// Messages come from the website. With [throwFailure] a sheet shows the
/// error itself.
Future<bool> runPaperAction(
  BuildContext context,
  WidgetRef ref,
  EventKey key,
  String name,
  List<Object?> args, {
  Map<String, String>? form,
  bool throwFailure = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final actions = ref.read(orgActionsProvider);
    final res = form == null ? await actions.run(name, args) : await actions.runForm(name, args, fields: form);
    if (res.message != null) messenger.showSnackBar(SnackBar(content: Text(res.message!)));
    ref
      ..invalidate(paperDataProvider(key))
      ..invalidate(paperBatchProvider)
      ..invalidate(eventHubProvider(key));
    return true;
  } on ActionFailure catch (e) {
    if (throwFailure) rethrow;
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    return false;
  }
}

Future<bool?> confirmPaper(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  bool danger = false,
}) => showDialog<bool>(
  context: context,
  builder: (ctx) => AlertDialog(
    title: Text(title),
    content: Text(body),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
      TextButton(
        style: danger ? TextButton.styleFrom(foregroundColor: ctx.tokens.danger) : null,
        onPressed: () => Navigator.pop(ctx, true),
        child: Text(yes),
      ),
    ],
  ),
);

class _SheetHead extends StatelessWidget {
  const _SheetHead(this.title, this.body, {this.error});
  final String title;
  final String body;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: context.text.titleLarge),
      const SizedBox(height: 4),
      Text(body, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
      const SizedBox(height: 14),
      if (error != null) ...[
        Text(error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        const SizedBox(height: 8),
      ],
    ],
  );
}

class _Choices<T> extends StatelessWidget {
  const _Choices({required this.options, required this.value, required this.onChanged});
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final (v, label) in options)
        ChoiceChip(label: Text(label), selected: v == value, onSelected: (_) => onChanged(v)),
    ],
  );
}

String? _phoneProblem(String v) {
  final d = v.replaceAll(RegExp(r'\D'), '');
  return d.isNotEmpty && d.length < 10 ? 'Enter a mobile number like 0300 1234567' : null;
}

/// Add or edit a paper seller (print.saveSeller): a team member sells on their
/// own phone (Sell screen); an outside person is a name you mark sales for.
class PaperSellerSheet extends ConsumerStatefulWidget {
  const PaperSellerSheet({super.key, required this.data, required this.eventKey, this.seller, this.account});
  final PaperData data;
  final EventKey eventKey;
  final SaleSeller? seller;

  /// Their numbers, to know if they can be removed.
  final SellerAccount? account;

  @override
  ConsumerState<PaperSellerSheet> createState() => _PaperSellerSheetState();
}

class _PaperSellerSheetState extends ConsumerState<PaperSellerSheet> {
  late String? _userId = widget.seller?.userId;
  late bool _team = widget.seller == null ? widget.data.team.isNotEmpty : widget.seller!.userId != null;
  late final _name = TextEditingController(text: widget.seller?.name ?? '');
  late final _phone = TextEditingController(text: formatPhone(widget.seller?.phone));
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = <String, String>{
      if (_team && _userId == null) 'userId': 'Choose a team member',
      if (!_team && _name.text.trim().isEmpty) 'name': 'Give the seller a name',
      'phone': ?_phoneProblem(_phone.text),
    };
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      if (await runPaperAction(
        context,
        ref,
        widget.eventKey,
        'print.saveSeller',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {
          'sellerId': widget.seller?.id ?? '',
          'userId': _team ? (_userId ?? '') : '',
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
        },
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

  Future<void> _remove() async {
    final s = widget.seller!;
    final ok = await confirmPaper(
      context,
      title: 'Remove ${s.name}?',
      body: 'Only possible when they have no tickets or money entries.',
      yes: 'Remove',
      danger: true,
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    try {
      if (await runPaperAction(context, ref, widget.eventKey, 'print.deleteSeller', [
        widget.data.org.slug,
        s.id,
      ], throwFailure: true)) {
        nav.pop();
      }
    } on ActionFailure catch (x) {
      setState(() => _error = x.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.seller;
    // D-043: an ambassador who joined by application uses their own account but is not in the team.
    final own = s?.userId != null && !widget.data.team.any((p) => p.userId == s!.userId) ? s!.userId : null;
    final people = [
      if (own != null) (own, '${s!.name} (own account)'),
      for (final p in widget.data.team) (p.userId, p.name),
    ];
    final a = widget.account;
    final canRemove = s != null && a != null && a.given == 0 && a.cash == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHead(
          s == null ? 'Add seller' : 'Edit ${s.name}',
          'A team member marks sales on their own phone (Sell screen). For an outside seller, write their name; you mark their sales and returns here.',
          error: _error,
        ),
        ChoiceRow<bool>(
          options: const [(true, 'Team member'), (false, 'Outside person')],
          value: _team,
          onChanged: (v) => setState(() => _team = v),
        ),
        const SizedBox(height: 12),
        if (_team) ...[
          if (people.isEmpty)
            Text('No one else is on the team yet. Invite people from the Team page.', style: context.text.bodySmall)
          else
            DropdownButtonFormField<String>(
              initialValue: people.any((p) => p.$1 == _userId) ? _userId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'Team member', errorText: _errors['userId']),
              items: [
                for (final (id, name) in people)
                  DropdownMenuItem(value: id, child: Text(name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _userId = v),
            ),
          const SizedBox(height: 14),
        ],
        LabeledField(
          label: _team ? 'Name (optional)' : 'Name',
          controller: _name,
          hint: _team ? 'Leave empty to use their profile name' : 'Ali Raza',
          error: _errors['name'],
          capitalization: TextCapitalization.words,
        ),
        LabeledField(
          label: 'Phone (optional)',
          controller: _phone,
          hint: '0300 1234567',
          keyboard: TextInputType.phone,
          error: _errors['phone'],
        ),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save seller')),
        if (canRemove) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            onPressed: _busy ? null : _remove,
            child: const Text('Remove seller'),
          ),
        ],
      ],
    );
  }
}

/// What a serial range action does (RANGE_ACTIONS on the website).
const rangeActions = <(String, String, String)>[
  ('assign', 'Give to seller', 'Hand a range of tickets to a seller (only tickets still in stock move).'),
  ('sell', 'Mark sold', 'Tickets sold and paid. Tickets found at the gate get the payment method filled in.'),
  ('comp', 'Free pass', 'Guests, sponsors, team: they get in, no money.'),
  ('return', 'Return unsold', 'Seller gave them back: they stop working at the gate and the places go back on sale.'),
  ('undo', 'Undo sale', 'Marked sold or free pass by mistake (not for tickets already used at the gate).'),
];

/// One form for every serial range action (print.range): give to a seller,
/// mark sold, free pass, return unsold, undo.
class RangeSheet extends ConsumerStatefulWidget {
  const RangeSheet({
    super.key,
    required this.data,
    required this.eventKey,
    this.action = 'assign',
    this.sellerId,
    this.allowAssign = true,
  });
  final PaperData data;
  final EventKey eventKey;
  final String action;
  final String? sellerId;
  final bool allowAssign;

  @override
  ConsumerState<RangeSheet> createState() => _RangeSheetState();
}

class _RangeSheetState extends ConsumerState<RangeSheet> {
  late String _action = widget.allowAssign || widget.action != 'assign' ? widget.action : 'sell';
  late String _seller = widget.sellerId ?? widget.data.sellers.where((s) => s.settledAt == null).firstOrNull?.id ?? '';
  String _method = 'cash';
  final _from = TextEditingController();
  final _to = TextEditingController();
  final _buyer = TextEditingController();
  final _buyerPhone = TextEditingController();
  final _note = TextEditingController();
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_from, _to, _buyer, _buyerPhone, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _single => _to.text.trim().isEmpty || parseSerial(_to.text) == parseSerial(_from.text);

  Future<void> _save() async {
    final from = parseSerial(_from.text);
    final to = parseSerial(_to.text) ?? from;
    final e = <String, String>{
      if (from == null) 'from': 'Enter a serial number, e.g. ${widget.data.examplePrefix}-0012',
      if (from != null && to != null && to < from) 'to': '"To" must be the same or after "From"',
      if (_single && (_action == 'sell' || _action == 'comp')) 'buyerPhone': ?_phoneProblem(_buyerPhone.text),
    };
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    if (_action == 'return') {
      final ok = await confirmPaper(
        context,
        title: 'Return these tickets?',
        body: 'Returned tickets stop working at the gate and their places go back on sale.',
        yes: 'Return',
        danger: true,
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      if (await runPaperAction(
        context,
        ref,
        widget.eventKey,
        'print.range',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {
          'action': _action,
          'from': _from.text.trim(),
          'to': _to.text.trim(),
          if (_action == 'assign') 'sellerId': _seller,
          if (_action == 'sell') 'method': _method,
          if ((_action == 'sell' || _action == 'comp') && _single) ...{
            'buyerName': _buyer.text.trim(),
            'buyerPhone': _buyerPhone.text.trim(),
          },
          if (_action == 'return') 'note': _note.text.trim(),
        },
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
    final current = rangeActions.firstWhere((a) => a.$1 == _action);
    final p = widget.data.examplePrefix;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHead('Update tickets', 'Use the serial numbers on the tickets.', error: _error),
        _Choices<String>(
          options: [
            for (final (k, label, _) in rangeActions)
              if (widget.allowAssign || k != 'assign') (k, label),
          ],
          value: _action,
          onChanged: (v) => setState(() => _action = v),
        ),
        const SizedBox(height: 8),
        Text(current.$3, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'From serial',
                controller: _from,
                hint: '$p-0001',
                mono: true,
                error: _errors['from'],
                capitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LabeledField(
                label: 'To (optional)',
                controller: _to,
                hint: '$p-0025',
                mono: true,
                error: _errors['to'],
                capitalization: TextCapitalization.characters,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        if (_action == 'assign') ...[
          DropdownButtonFormField<String>(
            initialValue: _seller,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Seller'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Organizer (take back from seller)')),
              for (final s in widget.data.sellers)
                DropdownMenuItem(
                  value: s.id,
                  enabled: s.settledAt == null,
                  child: Text(
                    s.settledAt == null ? s.name : '${s.name} (account closed)',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _seller = v ?? ''),
          ),
          const SizedBox(height: 14),
        ],
        if (_action == 'sell') ...[
          Text('Paid by', style: context.text.labelLarge),
          const SizedBox(height: 6),
          _Choices<String>(options: saleMethods, value: _method, onChanged: (v) => setState(() => _method = v)),
          const SizedBox(height: 14),
        ],
        if ((_action == 'sell' || _action == 'comp') && _single) ...[
          LabeledField(
            label: 'Buyer name (optional)',
            controller: _buyer,
            capitalization: TextCapitalization.words,
          ),
          LabeledField(
            label: 'Buyer phone (optional)',
            controller: _buyerPhone,
            hint: '0300 1234567',
            keyboard: TextInputType.phone,
            error: _errors['buyerPhone'],
          ),
        ],
        if (_action == 'return')
          LabeledField(label: 'Note (optional)', controller: _note, hint: 'e.g. Ali, unsold after the event'),
        FilledButton(
          style: _action == 'return' ? FilledButton.styleFrom(backgroundColor: context.tokens.danger) : null,
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving...' : current.$2),
        ),
      ],
    );
  }
}

/// Money received from a seller or the desk (print.addCash). A minus amount
/// corrects a mistake.
class CashSheet extends ConsumerStatefulWidget {
  const CashSheet({super.key, required this.data, required this.eventKey, required this.account});
  final PaperData data;
  final EventKey eventKey;
  final SellerAccount account;

  @override
  ConsumerState<CashSheet> createState() => _CashSheetState();
}

class _CashSheetState extends ConsumerState<CashSheet> {
  late final _amount = TextEditingController(
    text: widget.account.difference < 0 ? rupeesInput(-widget.account.difference) : '',
  );
  final _note = TextEditingController();
  String _method = 'cash';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _amount.text.trim().replaceAll(',', '');
    final n = double.tryParse(raw.replaceFirst(RegExp('^-'), ''));
    setState(() {
      _errors = n == null || n <= 0 ? const {'amount': 'Enter the amount in rupees'} : const {};
      _error = null;
    });
    if (_errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      if (await runPaperAction(
        context,
        ref,
        widget.eventKey,
        'print.addCash',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {'sellerId': widget.account.id ?? '', 'amount': raw, 'method': _method, 'note': _note.text.trim()},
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
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _SheetHead(
        'Money received: ${widget.account.name}',
        'Write each handover separately. Made a mistake? Add the same amount with a minus (e.g. -2000).',
        error: _error,
      ),
      LabeledField(
        label: 'Amount',
        controller: _amount,
        prefix: 'Rs ',
        hint: '12000',
        keyboard: const TextInputType.numberWithOptions(decimal: true, signed: true),
        error: _errors['amount'],
      ),
      Text('How', style: context.text.labelLarge),
      const SizedBox(height: 6),
      _Choices<String>(options: saleMethods, value: _method, onChanged: (v) => setState(() => _method = v)),
      const SizedBox(height: 14),
      LabeledField(label: 'Note (optional)', controller: _note, hint: 'e.g. first part, after day 1'),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save')),
    ],
  );
}

/// The buyer of one paper ticket (print.setBuyer). The gate shows this name.
class BuyerSheet extends ConsumerStatefulWidget {
  const BuyerSheet({super.key, required this.data, required this.ticket});
  final PaperBatchData data;
  final PaperTicket ticket;

  @override
  ConsumerState<BuyerSheet> createState() => _BuyerSheetState();
}

class _BuyerSheetState extends ConsumerState<BuyerSheet> {
  late final _name = TextEditingController(text: widget.ticket.buyer ?? '');
  late final _phone = TextEditingController(text: formatPhone(widget.ticket.phone));
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final p = _phoneProblem(_phone.text);
    setState(() => _error = p);
    if (p != null) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final d = widget.data;
    try {
      if (await runPaperAction(
        context,
        ref,
        (society: d.org.slug, event: d.event.slug),
        'print.setBuyer',
        [d.org.slug, widget.ticket.id, OrgActions.form],
        form: {'name': _name.text.trim(), 'phone': _phone.text.trim()},
        throwFailure: true,
      )) {
        nav.pop();
      }
    } on ActionFailure catch (x) {
      setState(() => _error = x.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.ticket;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetHead(
          'Buyer of ${t.serial}',
          'Optional, for your records. The scanner shows this name at the gate. Leave empty to clear.',
          error: _error,
        ),
        Text(
          [
            t.sale,
            if (t.seller != null) 'with ${t.seller}',
            if (t.checkedInAt != null) 'checked in ${formatTime(t.checkedInAt!)}',
          ].join(' · '),
          style: muted,
        ),
        const SizedBox(height: 12),
        LabeledField(label: 'Name', controller: _name, capitalization: TextCapitalization.words),
        LabeledField(label: 'Phone', controller: _phone, hint: '0300 1234567', keyboard: TextInputType.phone),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save buyer')),
      ],
    );
  }
}
