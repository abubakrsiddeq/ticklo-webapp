import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// Runs a website action for the ambassador screens, shows its message and
/// reloads the ambassador data. True when it worked. With [throwFailure] a
/// refusal is thrown (forms show the field errors), otherwise it is shown.
Future<bool> runAmbassadorAction(
  BuildContext context,
  WidgetRef ref,
  EventKey key,
  String name,
  List<Object?> args, {
  Map<String, String>? form,
  List<(String, String)> repeated = const [],
  bool throwFailure = false,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final actions = ref.read(orgActionsProvider);
    final res = form == null
        ? await actions.run(name, args)
        : await actions.runForm(name, args, fields: form, repeated: repeated);
    if (res.message != null) messenger.showSnackBar(SnackBar(content: Text(res.message!)));
    ref.invalidate(ambassadorDataProvider(key));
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

Future<T?> showFormSheet<T>(BuildContext context, Widget child) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
    child: SafeArea(
      child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 16), child: child),
    ),
  ),
);

/// Change an ambassador's code (ambassadors.setCode). Old links stop working.
class CodeSheet extends ConsumerStatefulWidget {
  const CodeSheet({super.key, required this.eventKey, required this.slug, required this.row});
  final EventKey eventKey;
  final String slug;
  final AmbassadorRow row;

  @override
  ConsumerState<CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends ConsumerState<CodeSheet> {
  late final _code = TextEditingController(text: widget.row.refCode);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final code = normalizeCode(_code.text);
    if (!isValidCode(code)) {
      setState(() => _error = 'Use 3 to 16 letters or digits');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    try {
      if (await runAmbassadorAction(context, ref, widget.eventKey, 'ambassadors.setCode', [
        widget.slug,
        widget.row.sellerId,
        code,
      ], throwFailure: true)) {
        nav.pop();
      }
    } on ActionFailure catch (e) {
      setState(() => _error = e.fieldErrors['code'] ?? e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Code for ${widget.row.name}', style: context.text.titleLarge),
      const SizedBox(height: 4),
      Text(
        'Old links with the previous code stop working, so send the new link again.',
        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _code,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        autocorrect: false,
        style: monoStyle(size: 16),
        decoration: InputDecoration(hintText: 'e.g. AYESHA', errorText: _error),
      ),
      const SizedBox(height: 14),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save code')),
    ],
  );
}

/// Log a reward the society handed over: money or a gift note
/// (ambassadors.addPayout). TickLO never holds or sends money.
class PayoutSheet extends ConsumerStatefulWidget {
  const PayoutSheet({super.key, required this.data, required this.eventKey, this.sellerId});
  final AmbassadorData data;
  final EventKey eventKey;
  final String? sellerId;

  @override
  ConsumerState<PayoutSheet> createState() => _PayoutSheetState();
}

class _PayoutSheetState extends ConsumerState<PayoutSheet> {
  late String? _seller = widget.sellerId;
  bool _gift = false;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final due = widget.data.rows.where((r) => r.sellerId == widget.sellerId).firstOrNull?.duePaisa ?? 0;
    if (due > 0) _amount.text = '${due ~/ 100}';
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final e = <String, String>{};
    if (_seller == null) e['sellerId'] = 'Choose the ambassador';
    final amount = _gift ? '' : _amount.text.trim();
    if (!_gift && !RegExp(r'^-?\d{1,7}(\.\d{1,2})?$').hasMatch(amount)) e['amount'] = 'Enter the amount in rupees';
    if (_gift && _note.text.trim().isEmpty) e['note'] = 'Write what was given, e.g. 2 VIP passes';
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
        'ambassadors.addPayout',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {'sellerId': _seller!, 'amount': amount, 'note': _note.text.trim()},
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
    final rows = widget.data.rows;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Log reward given', style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'What your society handed over. TickLO never holds or sends money.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        ChoiceRow<bool>(
          options: const [(false, 'Money'), (true, 'Gift note')],
          value: _gift,
          onChanged: (v) => setState(() => _gift = v),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _seller,
          isExpanded: true,
          decoration: InputDecoration(labelText: 'Ambassador', errorText: _errors['sellerId']),
          items: [
            for (final r in rows)
              DropdownMenuItem(
                value: r.sellerId,
                child: Text(
                  '${r.name} (${r.duePaisa > 0 ? '${formatPkr(r.duePaisa)} due' : 'Settled'})',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (v) => setState(() => _seller = v),
        ),
        const SizedBox(height: 14),
        if (!_gift)
          LabeledField(
            label: 'Amount (Rs)',
            controller: _amount,
            hint: 'e.g. 1300',
            keyboard: const TextInputType.numberWithOptions(signed: true, decimal: true),
            error: _errors['amount'],
            helper: 'A minus amount corrects an earlier entry.',
          ),
        LabeledField(
          label: _gift ? 'What was given *' : 'Note (how it was paid)',
          controller: _note,
          hint: _gift ? 'e.g. 2 free VIP passes' : 'e.g. JazzCash, cash at desk',
          error: _errors['note'],
        ),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save entry')),
      ],
    );
  }
}

/// Add an ambassador (a team member or an outside person) or change one's name
/// and phone (print.saveSeller); remove one without sales (print.deleteSeller).
class SellerSheet extends ConsumerStatefulWidget {
  const SellerSheet({super.key, required this.data, required this.eventKey, this.row, this.inline = false});
  final AmbassadorData data;
  final EventKey eventKey;
  final AmbassadorRow? row;

  /// Shown in a page (Add & applications), not a sheet: clears after adding.
  final bool inline;

  @override
  ConsumerState<SellerSheet> createState() => _SellerSheetState();
}

class _SellerSheetState extends ConsumerState<SellerSheet> {
  // A new ambassador starts as a team member (design 105), unless everyone is one already.
  late bool _team = widget.row == null
      ? widget.data.team.any((p) => !widget.data.rows.any((r) => r.userId == p.userId))
      : widget.row!.userId != null;
  late String? _userId = widget.row?.userId;
  late final _name = TextEditingController(text: widget.row?.name ?? '');
  late final _phone = TextEditingController(text: formatPhone(widget.row?.phone));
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
    final e = <String, String>{};
    if (_team && _userId == null) e['userId'] = 'Choose a team member';
    if (!_team && _name.text.trim().isEmpty) e['name'] = 'Give the ambassador a name';
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (phone.isNotEmpty && phone.length < 10) e['phone'] = 'Enter a mobile number like 0300 1234567';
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
        'print.saveSeller',
        [widget.data.org.slug, widget.data.event.id, OrgActions.form],
        form: {
          'sellerId': widget.row?.sellerId ?? '',
          'userId': _team ? (_userId ?? '') : '',
          'name': _name.text.trim(),
          'phone': _phone.text.trim(),
        },
        throwFailure: true,
      )) {
        if (widget.inline) {
          _name.clear();
          _phone.clear();
          if (mounted) setState(() => _userId = null);
        } else {
          nav.pop();
        }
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
    final r = widget.row!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Remove ${r.name}?'),
        content: const Text('Their link and code stop working. Ambassadors with sales cannot be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.tokens.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    try {
      if (await runAmbassadorAction(context, ref, widget.eventKey, 'print.deleteSeller', [
        widget.data.org.slug,
        r.sellerId,
      ], throwFailure: true)) {
        nav.pop();
      }
    } on ActionFailure catch (x) {
      setState(() => _error = x.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final taken = {for (final r in widget.data.rows) ?r.userId}..remove(widget.row?.userId);
    final people = widget.data.team.where((p) => !taken.contains(p.userId)).toList();
    final editing = widget.row != null;
    final r = widget.row;
    final canRemove = r != null && r.creditedTickets == 0 && r.paperSold == 0 && r.pendingTickets == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(editing ? 'Edit ${r!.name}' : 'Add an ambassador', style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'A team member sees their own numbers in the app. For an outside person, write their name; you see their numbers here.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        ChoiceRow<bool>(
          options: const [(true, 'Team member'), (false, 'Outside person')],
          value: _team,
          onChanged: (v) => setState(() => _team = v),
        ),
        const SizedBox(height: 12),
        if (_team) ...[
          if (people.isEmpty)
            Text(
              'Everyone on the team is an ambassador already. Invite more people from the Team page.',
              style: context.text.bodySmall,
            )
          else
            DropdownButtonFormField<String>(
              initialValue: people.any((p) => p.userId == _userId) ? _userId : null,
              isExpanded: true,
              decoration: InputDecoration(labelText: 'Team member', errorText: _errors['userId']),
              items: [
                for (final p in people) DropdownMenuItem(value: p.userId, child: Text(p.name, overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _userId = v),
            ),
          const SizedBox(height: 14),
        ],
        LabeledField(
          label: _team ? 'Name (optional)' : 'Full name *',
          controller: _name,
          hint: _team ? 'Leave empty to use their profile name' : 'e.g. Saad Mehmood',
          error: _errors['name'],
          capitalization: TextCapitalization.words,
        ),
        LabeledField(
          label: 'Mobile number (optional)',
          controller: _phone,
          hint: '0300 1234567',
          keyboard: TextInputType.phone,
          error: _errors['phone'],
          helper: 'For sending their link on WhatsApp.',
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : (editing ? 'Save' : 'Add ambassador')),
        ),
        if (canRemove) ...[
          const SizedBox(height: 8),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            onPressed: _busy ? null : _remove,
            child: const Text('Remove ambassador'),
          ),
        ],
      ],
    );
  }
}
