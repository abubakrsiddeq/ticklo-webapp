import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// D-087: how the Tickets screen groups ticket types (TICKET_GROUPS on the website).
const ticketGroups = <(String, String, String)>[
  ('pass', 'Passes', 'Main entry and every session included in passes.'),
  ('session', 'Single session tickets', 'Open only the sessions they name, e.g. a DJ night.'),
  ('entry', 'Entry tickets', 'Main entry only, no session.'),
  ('team', 'Competition entries', "Made by each competition's form on the Schedule screen."),
];

String ticketGroupOf(EditorTicket t) {
  if (t.registrationFor != null) return 'team';
  if (t.allSessions) return 'pass';
  return t.sessionIds.isEmpty ? 'entry' : 'session';
}

/// The name a ticket for one session starts with (defaultSessionTicketName).
String defaultSessionTicketName(String session) {
  final name = session.trim();
  if (name.isEmpty) return '';
  final full = RegExp(r'ticket$', caseSensitive: false).hasMatch(name) ? name : '$name ticket';
  return full.length > 80 ? full.substring(0, 80) : full;
}

/// ORG-05 / FES-15 Passes and tickets (design 82): ticket types, what each
/// opens, and the payment accounts buyers see.
class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key, required this.society, required this.event});
  final String society;
  final String event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final ev = ref.watch(orgEventProvider(key));
    final e = ev.value;
    final data = e == null ? null : ref.watch(scheduleProvider(e.event.id));
    if (e == null || data?.value == null) {
      final err = ev.error ?? data?.error;
      return Scaffold(
        appBar: const TAppBar(title: 'Tickets', center: true),
        body: err != null
            ? MessageView(icon: Icons.error_outline, title: 'Could not load tickets', body: actionError(err))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return _TicketsView(eventKey: key, org: e.org, event: e.event, data: data!.value!);
  }
}

class _TicketsView extends ConsumerWidget {
  const _TicketsView({required this.eventKey, required this.org, required this.event, required this.data});
  final EventKey eventKey;
  final Org org;
  final OrgEvent event;
  final ScheduleData data;

  bool get _editable => event.status != 'cancelled';
  bool get _askAccess => event.format != 'single' || data.sessions.isNotEmpty;
  List<ScheduleSession> get _choosable => data.sessions.where((s) => !s.isCompetition).toList();

  void _refresh(WidgetRef ref) {
    ref
      ..invalidate(scheduleProvider(event.id))
      ..invalidate(editorTicketsProvider(event.id))
      ..invalidate(eventHubProvider(eventKey))
      ..invalidate(orgHomeProvider(eventKey.society));
  }

  Future<void> _open(BuildContext context, WidgetRef ref, {EditorTicket? ticket, _Preset? preset}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _TicketSheet(
        org: org,
        event: event,
        ticket: ticket,
        preset: preset,
        sessions: _choosable,
        askAccess: _askAccess,
      ),
    );
    if (saved ?? false) _refresh(ref);
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    if (!(_askAccess && _choosable.isNotEmpty)) return _open(context, ref);
    final passSessions = _choosable.where((s) => s.passAccess).map((s) => s.name).join(', ');
    final preset = await showModalBottomSheet<_Preset>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          children: [
            Text('Add a ticket: what is it for?', style: ctx.text.headlineSmall),
            const SizedBox(height: 12),
            TCard(
              onTap: () => Navigator.pop(ctx, const _Preset.pass()),
              child: Row(
                children: [
                  Icon(Icons.confirmation_number_outlined, color: ctx.colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Festival pass', style: ctx.text.titleMedium),
                        Text(
                          'Main entry and ${passSessions.isEmpty ? 'the sessions you include in passes' : passSessions}',
                          style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text('Ticket for one session', style: ctx.text.titleSmall),
            Text(
              'Opens only that session, e.g. the DJ night.',
              style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            for (final s in _choosable)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.local_activity_outlined),
                title: Text(s.name),
                subtitle: Text(formatShortDateTime(s.startsAt)),
                trailing: const Icon(Icons.add),
                onTap: () => Navigator.pop(ctx, _Preset.session(s)),
              ),
          ],
        ),
      ),
    );
    if (preset != null && context.mounted) await _open(context, ref, preset: preset);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, EditorTicket t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${t.name}"?'),
        content: const Text('Nobody has booked it, so it can be deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: ctx.colors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!(ok ?? false) || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('events.deleteTicketType', [org.slug, event.id, t.id]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Ticket type deleted.')));
      _refresh(ref);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    }
  }

  String _opens(EditorTicket t) {
    if (t.allSessions) {
      final inPass = data.sessions.where((s) => s.passAccess).map((s) => s.name).join(', ');
      return 'Opens main entry${inPass.isEmpty ? '' : ' + $inPass'}';
    }
    final names = {for (final s in data.sessions) s.id: s.name};
    return 'Opens ${t.sessionIds.map((id) => names[id] ?? 'a session').join(', ')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tickets = data.tickets;
    final total = tickets.where((t) => t.registrationFor == null).fold<int>(0, (s, t) => s + t.quantity);
    final grouped = _askAccess && data.sessions.isNotEmpty;
    Widget card(EditorTicket t) => _TicketCard(
      ticket: t,
      opens: t.registrationFor != null || !grouped ? null : _opens(t),
      onTap: !_editable || t.registrationFor != null ? null : () => _open(context, ref, ticket: t),
      onDelete: !_editable || t.booked || t.registrationFor != null ? null : () => _delete(context, ref, t),
    );

    return Scaffold(
      appBar: TAppBar(
        title: ticketsLabel(event.format),
        subtitle: '${event.name} · ${switch (event.format) {
          'festival' => 'Festival',
          'competition' => 'Competition',
          _ => 'Single event',
        }}',
        center: true,
        actions: [
          if (_editable)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => _add(context, ref),
              child: const Text('+ Add'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh(ref);
          await ref.read(scheduleProvider(event.id).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (event.status == 'cancelled')
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: InfoBanner(
                  tone: PillTone.danger,
                  icon: Icons.block,
                  title: 'This event is cancelled',
                  body: 'Tickets cannot be changed.',
                ),
              ),
            if (!event.isFestival && tickets.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '$total of ${event.capacity} seats given to tickets.',
                  style: context.text.bodySmall?.copyWith(
                    color: total > event.capacity ? context.colors.error : context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            if (tickets.isEmpty)
              TCard(
                child: Column(
                  children: [
                    Icon(Icons.confirmation_number_outlined, size: 36, color: context.colors.primary),
                    const SizedBox(height: 8),
                    Text('No tickets yet', style: context.text.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      event.isCompetition
                          ? 'Team entries are made by the competition form on the Schedule screen. Add a ticket here for visitors.'
                          : 'Add at least one ticket type before you send the event for approval.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    if (_editable) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _add(context, ref),
                        icon: const Icon(Icons.add),
                        label: const Text('Add a ticket'),
                      ),
                    ],
                  ],
                ),
              )
            else if (grouped)
              for (final (key, title, hint) in ticketGroups)
                if (tickets.where((t) => ticketGroupOf(t) == key).toList() case final list when list.isNotEmpty) ...[
                  Text(title, style: context.text.titleMedium),
                  Text(hint, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                  const SizedBox(height: 8),
                  for (final t in list) card(t),
                  const SizedBox(height: 10),
                ]
            else
              for (final t in tickets) card(t),
            const SizedBox(height: 8),
            _AccountsCard(org: org, event: event, eventKey: eventKey, editable: _editable),
          ],
        ),
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Done'),
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, required this.opens, required this.onTap, required this.onDelete});
  final EditorTicket ticket;
  final String? opens;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = ticket;
    final early = t.earlyPricePaisa != null && t.earlyUntil != null && t.earlyUntil!.isAfter(DateTime.now())
        ? 'Early bird ${formatPkr(t.earlyPricePaisa!)} until ${formatShortDateTime(t.earlyUntil!)}'
        : null;
    final line = [
      '${t.quantity} tickets',
      if (t.taken > 0) '${t.taken} sold or held',
      ?early,
      if (t.requiresCard) 'Student card required',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TCard(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(t.name, style: context.text.titleMedium)),
                const SizedBox(width: 8),
                Text(formatPkr(t.pricePaisa, freeLabel: 'Free'), style: context.text.titleMedium),
              ],
            ),
            const SizedBox(height: 2),
            Text(line, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
            if (opens != null) ...[
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.door_front_door_outlined, size: 14, color: context.colors.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Expanded(child: Text(opens!, style: context.text.bodySmall)),
                ],
              ),
            ],
            if (t.registrationFor != null) ...[
              const SizedBox(height: 6),
              Text(
                'Team entry for ${t.registrationFor}. Change it in the competition on the Schedule screen.',
                style: context.text.bodySmall?.copyWith(color: context.colors.primary),
              ),
            ],
            if (t.booked) ...[
              const SizedBox(height: 8),
              Pill(
                'Price and card locked after the first booking (${t.taken} sold)',
                tone: PillTone.warning,
                icon: Icons.lock_outline,
                dense: true,
              ),
            ],
            if (onTap != null || onDelete != null) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (onDelete != null)
                    IconButton(
                      tooltip: 'Delete ${t.name}',
                      onPressed: onDelete,
                      icon: Icon(Icons.delete_outline, color: context.colors.error),
                    ),
                  if (onTap != null)
                    TextButton.icon(onPressed: onTap, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Edit')),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Which kind of new ticket a festival adds (NewTicketPreset).
class _Preset {
  const _Preset.pass() : session = null;
  const _Preset.session(ScheduleSession this.session);
  final ScheduleSession? session;
  bool get isPass => session == null;
}

/// Add or edit one ticket type (TypeForm on the website).
class _TicketSheet extends ConsumerStatefulWidget {
  const _TicketSheet({
    required this.org,
    required this.event,
    required this.ticket,
    required this.preset,
    required this.sessions,
    required this.askAccess,
  });

  final Org org;
  final OrgEvent event;
  final EditorTicket? ticket;
  final _Preset? preset;

  /// Sessions a ticket can open (not competitions).
  final List<ScheduleSession> sessions;
  final bool askAccess;

  @override
  ConsumerState<_TicketSheet> createState() => _TicketSheetState();
}

class _TicketSheetState extends ConsumerState<_TicketSheet> {
  late final EditorTicket? _t = widget.ticket;
  late final _name = TextEditingController(
    text:
        _t?.name ??
        (widget.preset?.session != null
            ? defaultSessionTicketName(widget.preset!.session!.name)
            : (widget.preset?.isPass ?? false)
            ? 'Festival pass'
            : ''),
  );
  late final _description = TextEditingController(text: _t?.description ?? '');
  late final _price = TextEditingController(text: _t == null ? '0' : rupeesInput(_t.pricePaisa));
  late final _quantity = TextEditingController(text: _t?.quantity.toString() ?? '');
  late final _earlyPrice = TextEditingController(text: rupeesInput(_t?.earlyPricePaisa));
  late DateTime? _earlyUntil = _t?.earlyUntil;
  late DateTime? _saleStarts = _t?.saleStartsAt;
  late DateTime? _saleEnds = _t?.saleEndsAt;
  late bool _card = _t?.requiresCard ?? false;
  late bool _all =
      _t?.allSessions ??
      (widget.preset != null
          ? widget.preset!.isPass
          : widget.sessions.isEmpty || widget.sessions.any((s) => s.passAccess));
  late final Set<String> _picked = {...?_t?.sessionIds, ?widget.preset?.session?.id};
  late bool _more = _saleStarts != null || _saleEnds != null || (_t?.description?.isNotEmpty ?? false);
  bool _busy = false;
  String? _error;
  Map<String, String> _errors = {};

  bool get _locked => _t?.booked ?? false;
  bool get _access => widget.askAccess && widget.sessions.isNotEmpty;

  @override
  void dispose() {
    for (final c in [_name, _description, _price, _quantity, _earlyPrice]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String> _check() {
    final e = <String, String>{};
    final name = _name.text.trim();
    if (name.isEmpty) e['name'] = 'Give the ticket a name';
    if (name.length > 80) e['name'] = 'At most 80 characters';
    final price = _price.text.trim();
    final rupees = RegExp(r'^\d+(\.\d{1,2})?$');
    if (!rupees.hasMatch(price)) {
      e['price'] = 'Rupees, e.g. 1500 (0 for free)';
    } else if (double.parse(price) > 1000000) {
      e['price'] = 'Price is too high';
    }
    final qty = int.tryParse(_quantity.text.trim());
    if (qty == null || qty < 1 || qty > 100000) e['quantity'] = 'Whole number, 1 to 100000';
    if (qty != null && _t != null && qty < _t.taken) e['quantity'] = "Can't go below ${_t.taken} (already taken)";
    final early = _earlyPrice.text.trim();
    if (early.isNotEmpty && !rupees.hasMatch(early)) e['early_price'] = 'Rupees, e.g. 1200';
    if (early.isNotEmpty != (_earlyUntil != null)) e['early_until'] = 'Give both the early-bird price and its last date';
    if (early.isNotEmpty && rupees.hasMatch(early) && rupees.hasMatch(price) && double.parse(early) >= double.parse(price)) {
      e['early_price'] = 'Must be lower than the normal price';
    }
    if (_saleStarts != null && _saleEnds != null && !_saleEnds!.isAfter(_saleStarts!)) {
      e['sale_ends_at'] = 'Sale end must be after sale start';
    }
    if (_access && !_all && _picked.isEmpty) e['access'] = 'Choose at least one session, or make it a pass.';
    return e;
  }

  Future<void> _save() async {
    final errors = _check();
    setState(() {
      _errors = errors;
      _error = errors.isEmpty ? null : 'Please check the form.';
    });
    if (errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final early = _earlyPrice.text.trim();
      final values = {
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'price': _price.text.trim(),
        'quantity': _quantity.text.trim(),
        'sale_starts_at': _saleStarts == null ? '' : pktInputValue(_saleStarts!),
        'sale_ends_at': _saleEnds == null ? '' : pktInputValue(_saleEnds!),
        'requires_student_card': _card,
        'early_price': early,
        'early_until': early.isEmpty || _earlyUntil == null ? '' : pktInputValue(_earlyUntil!),
      };
      final access = _access ? {'all': _all, 'sessionIds': _all ? <String>[] : _picked.toList()} : null;
      final res = await ref.read(orgActionsProvider).run('events.saveTicketType', [
        widget.org.slug,
        widget.event.id,
        _t?.id,
        values,
        access,
      ]);
      unawaited(HapticFeedback.mediumImpact());
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Ticket type saved.')));
      nav.pop(true);
    } on ActionFailure catch (e) {
      setState(() {
        _error = e.message;
        _errors = e.fieldErrors;
      });
    } on Object catch (e) {
      setState(() => _error = actionError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final passSessions = widget.sessions.where((s) => s.passAccess).map((s) => s.name).join(', ');
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [
          Row(
            children: [
              Expanded(child: Text(_t == null ? 'New ticket' : 'Edit ticket', style: context.text.headlineSmall)),
              if (_t != null)
                Flexible(
                  child: Text(
                    _t.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.labelMedium?.copyWith(color: context.colors.primary),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_locked) ...[
            InfoBanner(
              tone: PillTone.warning,
              icon: Icons.lock_outline,
              title: 'Tickets are already booked',
              body: "Price and the student card setting are locked. Quantity can't go below ${_t!.taken}.",
            ),
            const SizedBox(height: 12),
          ],
          if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 12)],
          LabeledField(
            label: 'Ticket name',
            controller: _name,
            hint: 'e.g. General, VIP, Early bird',
            capitalization: TextCapitalization.words,
            error: _errors['name'],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: 'Price (0 = free)',
                  controller: _price,
                  prefix: 'Rs ',
                  enabled: !_locked,
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  error: _errors['price'],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LabeledField(
                  label: 'How many',
                  controller: _quantity,
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  error: _errors['quantity'],
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: 'Early bird price',
                  controller: _earlyPrice,
                  prefix: 'Rs ',
                  hint: 'Optional',
                  keyboard: const TextInputType.numberWithOptions(decimal: true),
                  formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                  error: _errors['early_price'],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PktDateTimeField(
                  label: 'Early bird until',
                  value: _earlyUntil,
                  optional: true,
                  hint: 'Optional',
                  error: _errors['early_until'],
                  onChanged: (v) => setState(() => _earlyUntil = v),
                ),
              ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _card,
            onChanged: _locked ? null : (v) => setState(() => _card = v),
            title: const Text('Student card required at gate'),
            subtitle: const Text('A card photo with payment, and shown at the gate'),
          ),
          if (_access) ...[
            const Divider(height: 24),
            Text('What this ticket opens', style: context.text.titleSmall),
            const SizedBox(height: 4),
            RadioGroup<bool>(
              groupValue: _all,
              onChanged: (v) => setState(() => _all = v ?? _all),
              child: Column(
                children: [
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: true,
                    title: const Text('All-access pass'),
                    subtitle: Text(
                      'Main entry + ${passSessions.isEmpty ? 'sessions included in passes (none yet)' : passSessions}',
                    ),
                  ),
                  RadioListTile<bool>(
                    contentPadding: EdgeInsets.zero,
                    value: false,
                    title: const Text('Only these sessions'),
                  ),
                ],
              ),
            ),
            if (!_all)
              for (final s in widget.sessions)
                CheckboxListTile(
                  contentPadding: const EdgeInsets.only(left: 24),
                  dense: true,
                  value: _picked.contains(s.id),
                  onChanged: (v) => setState(() => v ?? false ? _picked.add(s.id) : _picked.remove(s.id)),
                  title: Text(s.name),
                  subtitle: Text(formatShortDateTime(s.startsAt)),
                ),
            if (_errors['access'] != null)
              Text(_errors['access']!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
            if (_locked)
              Text(
                'Tickets are sold: you can give more access, not less.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
          ] else if (widget.askAccess) ...[
            const Divider(height: 24),
            Text(
              'No sessions yet, so this ticket is for the main entry. Add sessions on the Schedule screen to sell passes and session tickets.',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 8),
          if (!_more)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _more = true),
                icon: const Icon(Icons.expand_more),
                label: const Text('Sale dates and description'),
              ),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: PktDateTimeField(
                    label: 'Sale starts',
                    value: _saleStarts,
                    optional: true,
                    hint: 'Right away',
                    onChanged: (v) => setState(() => _saleStarts = v),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PktDateTimeField(
                    label: 'Sale ends',
                    value: _saleEnds,
                    optional: true,
                    hint: 'At the event',
                    error: _errors['sale_ends_at'],
                    onChanged: (v) => setState(() => _saleEnds = v),
                  ),
                ),
              ],
            ),
            LabeledField(
              label: 'Description (optional)',
              controller: _description,
              maxLines: 3,
              hint: 'What it includes',
              formatters: [LengthLimitingTextInputFormatter(500)],
              error: _errors['description'],
            ),
          ],
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Saving…' : (_t == null ? 'Add ticket' : 'Save ticket')),
          ),
        ],
      ),
    );
  }
}

/// ORG-02: which of the society's accounts this event shows (AccountsPicker).
class _AccountsCard extends ConsumerStatefulWidget {
  const _AccountsCard({required this.org, required this.event, required this.eventKey, required this.editable});
  final Org org;
  final OrgEvent event;
  final EventKey eventKey;
  final bool editable;

  @override
  ConsumerState<_AccountsCard> createState() => _AccountsCardState();
}

class _AccountsCardState extends ConsumerState<_AccountsCard> {
  Set<String>? _chosen;
  bool _busy = false;

  Future<void> _save(Set<String> chosen) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('events.setAccounts', [
        widget.org.slug,
        widget.event.id,
        chosen.toList(),
      ]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Payment accounts updated.')));
      ref
        ..invalidate(eventAccountsProvider(widget.eventKey))
        ..invalidate(eventHubProvider(widget.eventKey));
      setState(() => _chosen = null);
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = ref.watch(eventAccountsProvider(widget.eventKey));
    final list = accounts.value;
    final saved = {for (final a in list ?? const <EventAccount>[]) if (a.shown) a.account.id};
    final chosen = _chosen ?? saved;
    final changed = _chosen != null && (_chosen!.length != saved.length || !_chosen!.containsAll(saved));
    return FormSection(
      title: 'Payment accounts to show buyers',
      subtitle: 'Buyers send money directly to these accounts.',
      children: [
        if (list == null)
          accounts.hasError
              ? Text(actionError(accounts.error!), style: TextStyle(color: context.colors.error))
              : const Padding(padding: EdgeInsets.only(bottom: 12), child: LinearProgressIndicator())
        else if (list.isEmpty) ...[
          Text(
            widget.org.isOwner
                ? 'No payment accounts yet. Paid tickets need at least one.'
                : 'No payment accounts yet. Ask the society owner to add one. Paid tickets need at least one.',
            style: context.text.bodyMedium,
          ),
          if (widget.org.isOwner)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () async {
                  await context.push(AppRoutes.orgPage(widget.org.slug, 'payment-accounts'));
                  if (mounted) ref.invalidate(eventAccountsProvider(widget.eventKey));
                },
                child: const Text('Add an account'),
              ),
            ),
          const SizedBox(height: 4),
        ] else ...[
          for (final a in list)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: chosen.contains(a.account.id),
              onChanged: !widget.editable || _busy
                  ? null
                  : (v) => setState(() {
                      final next = {...chosen};
                      v ?? false ? next.add(a.account.id) : next.remove(a.account.id);
                      _chosen = next;
                    }),
              title: Text(a.account.label),
              subtitle: Text(
                '${a.account.accountTitle} · ${a.account.accountNumber}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          if (chosen.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'No account is shown, so paid tickets cannot be bought.',
                style: context.text.bodySmall?.copyWith(color: context.tokens.warning),
              ),
            ),
          if (changed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FilledButton.tonal(
                onPressed: _busy ? null : () => _save(chosen),
                child: Text(_busy ? 'Saving…' : 'Save accounts'),
              ),
            ),
        ],
      ],
    );
  }
}
