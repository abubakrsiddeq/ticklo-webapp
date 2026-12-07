import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pick_image.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/form_builder_logic.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/session_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/form_builder_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/tickets_screen.dart' show defaultSessionTicketName;
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

final _rupees = RegExp(r'^\d+(\.\d{1,2})?$');

/// FES-15 add or edit a session or competition (design 83): poster, time and
/// place, how people get in (passes, its own ticket), and for competitions the
/// team size, fee and registration form. Pops `true` when saved.
class SessionEditorScreen extends ConsumerStatefulWidget {
  const SessionEditorScreen({
    super.key,
    required this.org,
    required this.event,
    required this.data,
    this.session,
    this.startKind = 'workshop',
  });

  final Org org;
  final OrgEvent event;
  final ScheduleData data;
  final ScheduleSession? session;
  final String startKind;

  @override
  ConsumerState<SessionEditorScreen> createState() => _SessionEditorScreenState();
}

class _SessionEditorScreenState extends ConsumerState<SessionEditorScreen> {
  late final ScheduleSession? _s = widget.session;
  late final ({EditorTicket? own, List<EditorTicket> all}) _tickets = _s == null
      ? (own: null, all: const <EditorTicket>[])
      : widget.data.ticketsOf(_s.id);
  late final EditorTicket? _own = _tickets.own;
  late final List<EditorTicket> _others = [
    for (final t in _tickets.all)
      if (t.id != _own?.id) t,
  ];

  late String _kind = _s?.kind ?? widget.startKind;
  late String _style = _s?.style ?? '';
  late final _name = TextEditingController(text: _s?.name ?? '');
  late final _venue = TextEditingController(text: _s?.venue ?? '');
  late final _capacity = TextEditingController(text: _s?.capacity?.toString() ?? '');
  late final _description = TextEditingController(text: _s?.description ?? '');
  late DateTime? _starts = _s?.startsAt ?? _defaultStart;
  late DateTime? _ends = _s?.endsAt ?? _defaultStart?.add(const Duration(hours: 2));
  late bool _listed = _s?.listed ?? defaultListed(_kind);
  late bool _listedTouched = _s != null;
  XFile? _poster;

  // How people get in (not competitions)
  late bool _passAccess = _s?.passAccess ?? defaultPassAccess(_kind);
  late bool _ownOn = _own != null || (_s == null && _kind == 'workshop');
  late final _tName = TextEditingController(text: _own?.name ?? '');
  late final _tPrice = TextEditingController(text: _own == null ? '' : rupeesInput(_own.pricePaisa));
  late final _tQty = TextEditingController(text: _own?.quantity.toString() ?? '');
  late final _tEarly = TextEditingController(text: rupeesInput(_own?.earlyPricePaisa));
  late DateTime? _tEarlyUntil = _own?.earlyUntil;
  late List<FormFieldDef> _ticketFields = _s?.ticketFields ?? defaultTicketFields();

  // Competitions
  late bool _team = _s == null || _s.teamMax > 1;
  late final _teamMin = TextEditingController(text: '${_s == null ? 2 : (_s.teamMax > 1 ? _s.teamMin : 2)}');
  late final _teamMax = TextEditingController(text: '${_s == null ? 4 : (_s.teamMax > 1 ? _s.teamMax : 4)}');
  late final _fee = TextEditingController(text: _s == null || _s.feePaisa == 0 ? '0' : rupeesInput(_s.feePaisa));
  late String _feeMode = _s?.feeMode ?? 'per_team';
  late final _earlyFee = TextEditingController(text: rupeesInput(_s?.earlyFeePaisa));
  late DateTime? _earlyUntil = _s?.earlyUntil;
  late DateTime? _regEnds = _s?.registrationEndsAt;
  late bool _needsApproval = _s?.needsApproval ?? false;
  late EditableForm _regForm = _s == null
      ? const EditableForm(member: defaultMemberFields)
      : EditableForm.competition(_s.raw['form']);

  final _scroll = ScrollController();
  bool _busy = false;
  String? _error;
  Map<String, String> _errors = {};

  DateTime? get _defaultStart {
    final e = widget.event.startsAt;
    return e.isBefore(DateTime.now()) ? null : e;
  }

  bool get _competition => _kind == 'competition';
  bool get _solo => !_team;
  bool get _formLocked => _s != null && (_competition ? _s.registered : _s.taken > 0);
  List<ScheduleSession> get _otherCompetitions => [
    for (final x in widget.data.sessions)
      if (x.isCompetition && x.id != _s?.id) x,
  ];

  @override
  void dispose() {
    for (final c in [
      _name,
      _venue,
      _capacity,
      _description,
      _tName,
      _tPrice,
      _tQty,
      _tEarly,
      _teamMin,
      _teamMax,
      _fee,
      _earlyFee,
    ]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _setKind(String k) => setState(() {
    _kind = k;
    if (!stylesForKind(k).any((x) => x.$1 == _style)) _style = '';
    if (!_listedTouched) _listed = defaultListed(k);
    if (_s == null) {
      _passAccess = defaultPassAccess(k);
      _ownOn = k == 'workshop';
    }
  });

  Map<String, String> _check() {
    final e = <String, String>{};
    final name = _name.text.trim();
    if (name.isEmpty) {
      e['name'] = 'Required';
    } else if (name.length > 120) {
      e['name'] = 'At most 120 characters';
    } else if (RegExp('[<>{}]').hasMatch(name)) {
      e['name'] = 'No < > { } or special characters';
    }
    if (_starts == null) e['starts_at'] = 'Choose the start';
    if (_ends == null) e['ends_at'] = 'Choose the end';
    if (_starts != null && _ends != null && !_ends!.isAfter(_starts!)) e['ends_at'] = 'Must be after the start';
    final cap = _capacity.text.trim();
    if (cap.isNotEmpty && (int.tryParse(cap) == null || int.parse(cap) < 1 || int.parse(cap) > 100000)) {
      e['capacity'] = 'Whole number, 1 to 100000';
    }
    if (_poster == null && (_s?.posterUrl?.isEmpty ?? true)) e['poster'] = 'Add a poster or banner for this session';
    if (_competition) {
      if (cap.isEmpty) e['capacity'] = _solo ? 'How many participants?' : 'How many teams?';
      e.addAll(teamSizeErrors(team: _team, min: _teamMin.text, max: _teamMax.text));
      final fee = _fee.text.trim().isEmpty ? '0' : _fee.text.trim();
      if (!_rupees.hasMatch(fee) || double.parse(fee) > 1000000) e['fee'] = 'Rupees, 0 to 10,00,000';
      final early = _earlyFee.text.trim();
      if (early.isNotEmpty && (!_rupees.hasMatch(early) || (_rupees.hasMatch(fee) && double.parse(early) >= double.parse(fee)))) {
        e['early_fee'] = 'Lower than the fee';
      }
      if (early.isNotEmpty != (_earlyUntil != null)) e['early_until'] = 'Give both the early-bird fee and its last date';
      if (_regEnds != null && _starts != null && _regEnds!.isAfter(_starts!)) {
        e['registration_ends_at'] = 'Must close before the competition starts';
      }
      final problem = checkForm(_regForm, ticket: false);
      if (problem != null) e['form'] = problem;
    } else {
      if (_ownOn) {
        final price = _tPrice.text.trim();
        if (!_rupees.hasMatch(price)) e['ticket_price'] = 'Rupees, e.g. 800 (0 for free)';
        final qty = _tQty.text.trim().isEmpty ? cap : _tQty.text.trim();
        if (qty.isEmpty) {
          e['ticket_quantity'] = 'How many tickets? (or set Seats above)';
        } else if (int.tryParse(qty) == null || int.parse(qty) < 1 || int.parse(qty) > 100000) {
          e['ticket_quantity'] = 'Whole number, 1 to 100000';
        }
        final early = _tEarly.text.trim();
        if (early.isNotEmpty && (!_rupees.hasMatch(early) || (_rupees.hasMatch(price) && double.parse(early) >= double.parse(price)))) {
          e['ticket_early_price'] = 'Must be lower than the normal price';
        }
        if (early.isNotEmpty != (_tEarlyUntil != null)) e['ticket_early_until'] = 'Give both the early-bird price and its last date';
      }
      final problem = checkForm(EditableForm(member: _ticketFields), ticket: true);
      if (problem != null) e['form'] = problem;
    }
    return e;
  }

  /// Problems are shown at the top of the form.
  void _toTop() {
    if (_scroll.hasClients) {
      unawaited(_scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut));
    }
  }

  Future<void> _save() async {
    final errors = _check();
    setState(() {
      _errors = errors;
      _error = errors.isEmpty ? null : 'Please check the form.';
    });
    if (errors.isNotEmpty) return _toTop();
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = [if (_poster != null) await imagePart('poster', _poster!)];
      if (files.any((f) => f.length > maxUploadBytes)) {
        throw const ActionFailure('Poster must be 5 MB or smaller.', fieldErrors: {'poster': 'Up to 5 MB'});
      }
      final styles = stylesForKind(_kind);
      final sendOwn = !_competition && !(!_ownOn && _own == null) && !(_own == null && _others.isNotEmpty);
      final v = <String, Object?>{
        'name': _name.text.trim(),
        'kind': _kind,
        'description': _description.text.trim(),
        'venue': _venue.text.trim(),
        'starts_at': pktInputValue(_starts!),
        'ends_at': pktInputValue(_ends!),
        'capacity': _capacity.text.trim(),
        'pass_access': _passAccess,
        'questions': const <Object>[],
        'participation': _team ? 'team' : 'individual',
        'listed': _listed,
        'style': styles.any((x) => x.$1 == _style) ? _style : '',
        if (_competition) 'form': _regForm.toJson() else 'ticket_fields': [for (final f in _ticketFields) f.toJson()],
        'team_min': _team ? _teamMin.text.trim() : '1',
        'team_max': _team ? _teamMax.text.trim() : '1',
        'fee_mode': _feeMode,
        'fee': _fee.text.trim().isEmpty ? '0' : _fee.text.trim(),
        'needs_approval': _needsApproval,
        'registration_ends_at': _regEnds == null ? '' : pktInputValue(_regEnds!),
        'early_fee': _earlyFee.text.trim(),
        'early_until': _earlyFee.text.trim().isEmpty || _earlyUntil == null ? '' : pktInputValue(_earlyUntil!),
        if (sendOwn)
          'own_ticket': {
            'enabled': _ownOn,
            'id': _own?.id,
            'name': _tName.text.trim(),
            'price': _tPrice.text.trim(),
            'quantity': _tQty.text.trim(),
            'early_price': _tEarly.text.trim(),
            'early_until': _tEarly.text.trim().isEmpty || _tEarlyUntil == null ? '' : pktInputValue(_tEarlyUntil!),
          },
      };
      final res = await ref
          .read(orgActionsProvider)
          .runForm('sessions.save', [widget.org.slug, widget.event.id, _s?.id, v, OrgActions.form], files: files);
      final problem = res.data is Map ? (res.data! as Map)['ticketProblem'] : null;
      unawaited(HapticFeedback.mediumImpact());
      messenger.showSnackBar(
        SnackBar(content: Text(problem is String ? problem : (res.message ?? 'Session saved.'))),
      );
      nav.pop(true);
    } on ActionFailure catch (e) {
      setState(() {
        _error = e.message;
        _errors = e.fieldErrors;
      });
      _toTop();
    } on Object catch (e) {
      setState(() => _error = actionError(e));
      _toTop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    final s = _s!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${s.name}"?'),
        content: const Text('Sessions with bookings or registrations cannot be deleted.'),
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
    if (!(ok ?? false) || !mounted) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('sessions.delete', [widget.org.slug, s.id]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Session deleted.')));
      nav.pop(true);
    } on Object catch (e) {
      setState(() => _error = actionError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editForm() async {
    final out = await Navigator.of(context).push<EditableForm>(
      MaterialPageRoute(
        builder: (_) => _competition
            ? FormBuilderScreen(
                title: 'Registration form',
                initial: _regForm,
                ticketMode: false,
                solo: _solo,
                locked: _formLocked,
                sources: [
                  for (final c in _otherCompetitions) (label: c.name, form: EditableForm.competition(c.raw['form'])),
                ],
              )
            : FormBuilderScreen(
                title: 'Details on each ticket',
                initial: EditableForm(member: _ticketFields),
                ticketMode: true,
                locked: _formLocked,
              ),
      ),
    );
    if (out == null) return;
    setState(() {
      if (_competition) {
        _regForm = out;
      } else {
        _ticketFields = out.member;
      }
      _errors = {..._errors}..remove('form');
    });
  }

  Widget _hint(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Text(text, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
  );

  Widget _err(String? text) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(text, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final styles = stylesForKind(_kind);
    final passes = widget.data.passes;
    final questions = _competition
        ? _regForm.member.where((f) => !f.hidden).length + _regForm.team.where((f) => !f.hidden).length
        : _ticketFields.where((f) => !f.hidden).length;
    return Scaffold(
      appBar: TAppBar(
        title: s == null ? (_competition ? 'New competition' : 'New session') : 'Edit ${s.name}',
        subtitle: widget.event.name,
        center: true,
        actions: [
          if (s != null)
            CircleIconButton(icon: Icons.delete_outline, tooltip: 'Delete session', onPressed: _busy ? null : _delete),
        ],
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 14)],
          const FieldLabel('Poster / banner'),
          PosterPickTile(
            file: _poster,
            url: s?.posterUrl,
            error: _errors['poster'],
            onPick: () async {
              final f = await pickImage(context, maxWidth: 2000, camera: false);
              if (f != null) setState(() => _poster = f);
            },
          ),
          LabeledField(
            label: 'Name',
            controller: _name,
            hint: _competition ? 'e.g. Startup Pitch, Speed Programming' : 'e.g. AI Workshop, Qawwali Night',
            capitalization: TextCapitalization.words,
            formatters: [LengthLimitingTextInputFormatter(120)],
            error: _errors['name'],
          ),
          const FieldLabel('Kind'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (k, label) in sessionKinds)
                ChoiceChip(label: Text(label), selected: _kind == k, onSelected: (_) => _setKind(k)),
            ],
          ),
          _err(_errors['kind']),
          const SizedBox(height: 14),
          if (styles.isNotEmpty) ...[
            FieldLabel(_kind == 'concert' ? 'What kind of night?' : 'What kind of event?'),
            DropdownButtonFormField<String>(
              initialValue: styles.any((x) => x.$1 == _style) ? _style : '',
              isExpanded: true,
              decoration: InputDecoration(errorText: _errors['style']),
              items: [
                const DropdownMenuItem(value: '', child: Text('Not sure')),
                for (final (k, label) in styles) DropdownMenuItem(value: k, child: Text(label)),
              ],
              onChanged: (v) => setState(() => _style = v ?? ''),
            ),
            const SizedBox(height: 4),
            _hint('Used to suggest the right printed ticket designs.'),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PktDateTimeField(
                  label: 'Starts (PKT)',
                  value: _starts,
                  error: _errors['starts_at'],
                  onChanged: (v) => setState(() {
                    _starts = v;
                    if (v != null && (_ends == null || !_ends!.isAfter(v))) _ends = v.add(const Duration(hours: 2));
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PktDateTimeField(
                  label: 'Ends (PKT)',
                  value: _ends,
                  error: _errors['ends_at'],
                  onChanged: (v) => setState(() => _ends = v),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: LabeledField(
                  label: 'Venue',
                  controller: _venue,
                  hint: widget.event.venue ?? 'e.g. Lab 3',
                  helper: 'Empty = the event venue',
                  capitalization: TextCapitalization.words,
                  formatters: [LengthLimitingTextInputFormatter(200)],
                  error: _errors['venue'],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: LabeledField(
                  label: _competition ? (_solo ? 'Max people' : 'Max teams') : 'Seats',
                  controller: _capacity,
                  hint: _competition ? (_solo ? '100' : '30') : 'No limit',
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  error: _errors['capacity'],
                ),
              ),
            ],
          ),
          if (_competition) ..._competitionFields() else ..._wayIn(passes),
          FormSection(
            title: _competition ? 'Registration form' : 'Details on each ticket',
            subtitle: _formLocked
                ? (_competition
                      ? 'Teams have registered: questions can be hidden, not removed.'
                      : 'Tickets are booked: details can be hidden, not removed.')
                : (_competition
                      ? 'What each participant and team fills in.'
                      : 'What the buyer fills in for every ticket of this session.'),
            children: [
              _err(_errors['form']),
              OutlinedButton.icon(
                onPressed: _editForm,
                icon: const Icon(Icons.edit_note),
                label: Text(questions == 0 ? 'Add questions' : 'Edit questions ($questions asked)'),
              ),
              const SizedBox(height: 12),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _listed,
            onChanged: (v) => setState(() {
              _listed = v;
              _listedTouched = true;
            }),
            title: const Text('Show on the Events page'),
            subtitle: const Text('Its own card with this poster, so people find it without opening the festival.'),
          ),
          const SizedBox(height: 8),
          LabeledField(
            label: 'Description (optional)',
            controller: _description,
            maxLines: 4,
            hint: 'What happens, who should come, what to bring',
            capitalization: TextCapitalization.sentences,
            formatters: [LengthLimitingTextInputFormatter(2000)],
            error: _errors['description'],
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : (s == null ? (_competition ? 'Add competition' : 'Add session') : 'Save session')),
        ),
      ),
    );
  }

  /// D-087: "How do people get in?" – festival passes and/or its own ticket.
  List<Widget> _wayIn(List<EditorTicket> passes) => [
    FormSection(
      title: 'How do people get in?',
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _passAccess,
          onChanged: (v) => setState(() => _passAccess = v ?? false),
          title: const Text('Included in festival passes'),
          subtitle: Text(
            passes.isEmpty
                ? 'No pass yet. Add one on the Tickets screen.'
                : 'Pass holders get in: ${passes.map((p) => p.name).join(', ')}',
          ),
        ),
        if (_own == null && _others.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: InfoBanner(
              icon: Icons.confirmation_number_outlined,
              title: 'Opened by ${_others.map((t) => t.name).join(', ')}',
              body: 'These tickets open more than this session. Change them on the Tickets screen.',
            ),
          )
        else ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _ownOn,
            onChanged: (v) => setState(() => _ownOn = v ?? false),
            title: const Text('Sell its own ticket'),
            subtitle: Text(
              _own != null && !_ownOn
                  ? 'Saving removes "${_own.name}".'
                  : 'A ticket that opens only this session.',
            ),
          ),
          if (_ownOn) ...[
            if (_own?.booked ?? false)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Pill('Booked: the price is locked', tone: PillTone.warning, icon: Icons.lock_outline, dense: true),
              ),
            LabeledField(
              label: 'Ticket name',
              controller: _tName,
              hint: defaultSessionTicketName(_name.text).isEmpty ? 'e.g. Workshop ticket' : defaultSessionTicketName(_name.text),
              capitalization: TextCapitalization.words,
              error: _errors['ticket_name'],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledField(
                    label: 'Price (0 = free)',
                    controller: _tPrice,
                    prefix: 'Rs ',
                    enabled: !(_own?.booked ?? false),
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                    formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    error: _errors['ticket_price'],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LabeledField(
                    label: 'How many',
                    controller: _tQty,
                    hint: 'Same as seats',
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    error: _errors['ticket_quantity'],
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
                    controller: _tEarly,
                    prefix: 'Rs ',
                    hint: 'Optional',
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                    formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                    error: _errors['ticket_early_price'],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: PktDateTimeField(
                    label: 'Early bird until',
                    value: _tEarlyUntil,
                    optional: true,
                    hint: 'Optional',
                    error: _errors['ticket_early_until'],
                    onChanged: (v) => setState(() => _tEarlyUntil = v),
                  ),
                ),
              ],
            ),
          ],
        ],
        if (!_passAccess || passes.isEmpty)
          if (!_ownOn && _others.isEmpty && _own == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'Nobody can get in yet: include it in a pass, or sell its own ticket.',
                style: context.text.bodySmall?.copyWith(color: context.tokens.danger),
              ),
            ),
        _err(_errors['own_ticket']),
      ],
    ),
  ];

  List<Widget> _competitionFields() => [
    FormSection(
      title: 'Competition rules',
      children: [
        const FieldLabel('Who can take part?'),
        OptionCards<bool>(
          options: const [
            (false, 'Individuals', 'One person per entry'),
            (true, 'Teams', 'A leader registers the team'),
          ],
          value: _team,
          onChanged: (v) => setState(() => _team = v),
        ),
        const SizedBox(height: 14),
        if (_team)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: LabeledField(
                  label: 'Min members',
                  controller: _teamMin,
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  error: _errors['team_min'],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: LabeledField(
                  label: 'Max members',
                  controller: _teamMax,
                  helper: 'Up to $teamSizeLimit',
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly],
                  error: _errors['team_max'],
                ),
              ),
            ],
          ),
        LabeledField(
          label: _solo ? 'Entry fee per person (0 = free)' : 'Entry fee (0 = free)',
          controller: _fee,
          prefix: 'Rs ',
          keyboard: const TextInputType.numberWithOptions(decimal: true),
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
          error: _errors['fee'],
        ),
        if (_team) ...[
          const FieldLabel('Fee is'),
          ChoiceRow<String>(
            options: const [('per_team', 'Per team'), ('per_member', 'Per member')],
            value: _feeMode,
            onChanged: (v) => setState(() => _feeMode = v),
          ),
          const SizedBox(height: 14),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LabeledField(
                label: 'Early bird fee',
                controller: _earlyFee,
                prefix: 'Rs ',
                hint: 'Optional',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                error: _errors['early_fee'],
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
        PktDateTimeField(
          label: 'Registration closes (PKT)',
          value: _regEnds,
          optional: true,
          hint: 'When the competition starts',
          error: _errors['registration_ends_at'],
          onChanged: (v) => setState(() => _regEnds = v),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _needsApproval,
          onChanged: (v) => setState(() => _needsApproval = v),
          title: Text(_solo ? 'Shortlist participants before they pay' : 'Shortlist teams before they pay'),
          subtitle: Text(
            '${_solo ? 'People' : 'Teams'} apply first; you or the session manager accept them, then they pay.',
          ),
        ),
        const SizedBox(height: 8),
      ],
    ),
  ];
}
