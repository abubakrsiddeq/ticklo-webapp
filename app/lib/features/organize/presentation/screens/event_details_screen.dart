import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pick_image.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/form_builder_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/form_builder_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:ticklo/features/organize/presentation/widgets/pkt_fields.dart';

/// ORG-04 event details (design 81): poster, name, description, dates, venue,
/// seats, who can find it, and the details asked on every ticket. New events
/// are created as drafts; the website decides the next page (tickets, or the
/// schedule for festivals and competitions).
class EventDetailsScreen extends ConsumerWidget {
  const EventDetailsScreen.create({super.key, required this.society, required String this.format, this.onBack})
    : event = null;
  const EventDetailsScreen.edit({super.key, required this.society, required String this.event})
    : format = null,
      onBack = null;

  final String society;
  final String? event;
  final String? format;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (event == null) return _DetailsForm(society: society, format: format!, onBack: onBack);
    final ev = ref.watch(orgEventProvider((society: society, event: event!)));
    final id = ev.value?.event.id;
    final form = id == null ? null : ref.watch(eventFormProvider(id));
    final data = form?.value;
    if (data == null) {
      final err = ev.error ?? form?.error;
      return Scaffold(
        appBar: const TAppBar(title: 'Event details', center: true),
        body: err != null
            ? MessageView(icon: Icons.error_outline, title: 'Could not open the event', body: actionError(err))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return _DetailsForm(society: society, format: data.format, initial: data);
  }
}

class _DetailsForm extends ConsumerStatefulWidget {
  const _DetailsForm({required this.society, required this.format, this.initial, this.onBack});
  final String society;
  final String format;
  final EventForm? initial;
  final VoidCallback? onBack;

  @override
  ConsumerState<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends ConsumerState<_DetailsForm> {
  late final EventForm? _e = widget.initial;
  late final _name = TextEditingController(text: _e?.name);
  late final _description = TextEditingController(text: _e?.description);
  late final _venue = TextEditingController(text: _e?.venue);
  late final _capacity = TextEditingController(text: _e?.capacity?.toString() ?? '');
  late final _maxPerOrder = TextEditingController(text: _e?.maxPerOrder?.toString() ?? '4');
  late DateTime? _starts = _e?.startsAt;
  late DateTime? _ends = _e?.endsAt;
  late String _visibility = _e?.visibility ?? 'public';
  late List<FormFieldDef> _ticketFields = _e?.ticketFields ?? defaultTicketFields();
  XFile? _poster;
  bool _removePoster = false;
  final _scroll = ScrollController();
  bool _busy = false;
  String? _error;
  Map<String, String> _errors = {};

  bool get _creating => _e == null;
  bool get _festival => widget.format == 'festival';
  String get _kindLabel => switch (widget.format) {
    'festival' => 'Festival',
    'competition' => 'Competition',
    _ => 'Single event',
  };

  @override
  void dispose() {
    for (final c in [_name, _description, _venue, _capacity, _maxPerOrder]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  Map<String, String> _check() {
    final e = <String, String>{};
    final name = _name.text.trim();
    if (name.length < 3) e['name'] = 'At least 3 characters';
    if (name.length > 150) e['name'] = 'At most 150 characters';
    final venue = _venue.text.trim();
    if (venue.length < 2) e['venue'] = 'Where is it? e.g. Main Auditorium, LUMS';
    if (_starts == null) e['starts_at'] = 'Choose the start';
    if (_ends == null) e['ends_at'] = 'Choose the end';
    if (_starts != null && _ends != null && !_ends!.isAfter(_starts!)) e['ends_at'] = 'Must be after the start';
    if (_creating && _starts != null && _starts!.isBefore(DateTime.now())) e['starts_at'] = 'Choose a future date and time';
    if (!_festival) {
      final cap = int.tryParse(_capacity.text.trim());
      if (cap == null || cap < 1 || cap > 100000) e['capacity'] = 'Whole number, 1 to 100000';
      final max = int.tryParse(_maxPerOrder.text.trim());
      if (max == null || max < 1 || max > 20) e['max_tickets_per_order'] = '1 to 20';
      final problem = checkForm(EditableForm(member: _ticketFields), ticket: true);
      if (problem != null) e['ticket_form'] = problem;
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
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = [if (_poster != null) await imagePart('poster', _poster!)];
      if (files.any((f) => f.length > maxUploadBytes)) {
        throw const ActionFailure('Poster must be 5 MB or smaller.', fieldErrors: {'poster': 'Up to 5 MB'});
      }
      final fields = {
        'format': widget.format,
        'name': _name.text.trim(),
        'description': _description.text.trim(),
        'venue': _venue.text.trim(),
        'starts_at': pktInputValue(_starts!),
        'ends_at': pktInputValue(_ends!),
        'visibility': _visibility,
        if (!_festival) ...{
          'capacity': _capacity.text.trim(),
          'max_tickets_per_order': _maxPerOrder.text.trim(),
          'ticket_form': jsonEncode([for (final f in _ticketFields) f.toJson()]),
        },
        if (_removePoster && _poster == null) 'remove_poster': 'on',
      };
      final actions = ref.read(orgActionsProvider);
      if (_creating) {
        final res = await actions.runForm('events.create', [widget.society, OrgActions.form], fields: fields, files: files);
        ref.invalidate(orgHomeProvider(widget.society));
        unawaited(HapticFeedback.mediumImpact());
        messenger.showSnackBar(const SnackBar(content: Text('Draft created. Nobody can see it until TickLO approves it.')));
        // The website says the next step: tickets, or the schedule (festivals and competitions).
        final web = Uri.tryParse(res.redirect ?? '');
        final eventSlug = web?.pathSegments.elementAtOrNull(3);
        final next = AppRoutes.fromWebPath(res.redirect);
        final add = web?.queryParameters['add'];
        if (eventSlug != null) {
          final hub = AppRoutes.orgEvent(widget.society, eventSlug);
          unawaited(router.pushReplacement(hub));
          if (next != null && next != hub) unawaited(router.push(add == null ? next : '$next?add=$add'));
        } else if (mounted) {
          router.pop();
        }
      } else {
        final res = await actions.runForm(
          'events.update',
          [widget.society, _e!.id, OrgActions.form],
          fields: fields,
          files: files,
        );
        final key = (society: widget.society, event: _e.slug);
        ref
          ..invalidate(eventFormProvider(_e.id))
          ..invalidate(orgEventProvider(key))
          ..invalidate(eventHubProvider(key))
          ..invalidate(orgHomeProvider(widget.society));
        messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Event saved.')));
        if (mounted) router.pop();
      }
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

  Future<void> _editQuestions() async {
    final out = await Navigator.of(context).push<EditableForm>(
      MaterialPageRoute(
        builder: (_) => FormBuilderScreen(
          title: 'Details on each ticket',
          initial: EditableForm(member: _ticketFields),
          ticketMode: true,
          locked: _e?.formLocked ?? false,
        ),
      ),
    );
    if (out != null) setState(() => _ticketFields = out.member);
  }

  FormFieldDef? _field(String id) => _ticketFields.where((f) => f.id == id).firstOrNull;

  void _setLevel(String id, String level) => setState(() {
    _ticketFields = [for (final f in _ticketFields) f.id == id ? withLevel(f, level) : f];
  });

  @override
  Widget build(BuildContext context) {
    final e = _e;
    final own = _ticketFields.where((f) => !f.builtin && !f.hidden).length;
    return Scaffold(
      appBar: TAppBar(
        title: 'Event details',
        subtitle: _creating ? '$_kindLabel · Step 1 of ${_festival ? 3 : 4}' : e!.name,
        center: true,
        onBack: widget.onBack,
      ),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 14)],
          FieldLabel(_festival ? 'Festival poster' : 'Event poster', trailing: Text('Up to 5 MB', style: context.text.bodySmall)),
          PosterPickTile(
            file: _poster,
            url: _removePoster ? null : e?.posterUrl,
            error: _errors['poster'],
            onPick: () async {
              final f = await pickImage(context, maxWidth: 2000, camera: false);
              if (f != null) setState(() => _poster = f);
            },
          ),
          if (e?.posterUrl != null && _poster == null)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _removePoster,
              onChanged: (v) => setState(() => _removePoster = v ?? false),
              title: const Text('Remove the current poster'),
            ),
          LabeledField(
            label: switch (widget.format) {
              'festival' => 'Festival name',
              'competition' => 'Competition / event name',
              _ => 'Event name',
            },
            controller: _name,
            hint: switch (widget.format) {
              'festival' => 'e.g. Aurex 2026',
              'competition' => 'e.g. CodeFest Hackathon 2026',
              _ => 'e.g. Winter Gala 2026',
            },
            capitalization: TextCapitalization.words,
            error: _errors['name'],
          ),
          LabeledField(
            label: 'Description',
            controller: _description,
            maxLines: 5,
            hint: 'What happens, who it is for, what to bring',
            capitalization: TextCapitalization.sentences,
            error: _errors['description'],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: PktDateTimeField(
                  label: _festival ? 'First day (PKT)' : 'Starts (PKT)',
                  value: _starts,
                  error: _errors['starts_at'],
                  onChanged: (v) => setState(() {
                    _starts = v;
                    if (v != null && (_ends == null || !_ends!.isAfter(v))) _ends = v.add(const Duration(hours: 3));
                  }),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PktDateTimeField(
                  label: _festival ? 'Last day (PKT)' : 'Ends (PKT)',
                  value: _ends,
                  error: _errors['ends_at'],
                  onChanged: (v) => setState(() => _ends = v),
                ),
              ),
            ],
          ),
          if (!_festival && widget.format != 'single')
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'All sessions must fit between start and end.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          LabeledField(
            label: 'Venue',
            controller: _venue,
            hint: 'e.g. Main Auditorium, LUMS',
            capitalization: TextCapitalization.words,
            error: _errors['venue'],
          ),
          if (!_festival)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: LabeledField(
                    label: 'Total capacity',
                    controller: _capacity,
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    error: _errors['capacity'],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LabeledField(
                    label: 'Max per order',
                    controller: _maxPerOrder,
                    keyboard: TextInputType.number,
                    formatters: [FilteringTextInputFormatter.digitsOnly],
                    error: _errors['max_tickets_per_order'],
                  ),
                ),
              ],
            )
          else
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                'Seats are set for each session on the next step.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          const FieldLabel('Who can find this event?'),
          OptionCards<String>(
            options: const [('public', 'Public', 'Anyone on TickLO'), ('link_only', 'Hidden', 'Only with the link')],
            value: _visibility,
            onChanged: (v) => setState(() => _visibility = v),
          ),
          const SizedBox(height: 18),
          if (!_festival)
            FormSection(
              title: 'Details asked on each ticket',
              subtitle: e?.formLocked ?? false
                  ? 'Tickets are booked, so details can be hidden but not removed.'
                  : 'The buyer fills these in for every ticket.',
              children: [
                for (final (id, label) in const [('name', 'Holder name'), ('university', 'University')])
                  if (_field(id) case final f?)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          Text(label, style: context.text.bodyLarge),
                          ChoiceRow<String>(
                            options: const [('off', 'Off'), ('optional', 'Optional'), ('required', 'Required')],
                            value: levelOf(f),
                            onChanged: (v) => _setLevel(id, v),
                          ),
                        ],
                      ),
                    ),
                if (_errors['ticket_form'] != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(_errors['ticket_form']!, style: TextStyle(color: context.colors.error)),
                  ),
                OutlinedButton.icon(
                  onPressed: _editQuestions,
                  icon: const Icon(Icons.tune, size: 18),
                  label: Text(own == 0 ? 'More details and questions' : 'Questions ($own of your own)'),
                ),
                const SizedBox(height: 12),
              ],
            ),
          if (_creating)
            Text(
              'Your active payment accounts are shown to buyers. You can change them on the Tickets step.',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : (_creating ? 'Save & continue' : 'Save details')),
        ),
      ),
    );
  }
}
