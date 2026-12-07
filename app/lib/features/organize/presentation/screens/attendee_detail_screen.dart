import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/attendees_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/screens/attendees_screen.dart';

/// The custom questions of the event's ticket form with this ticket's answers
/// (answerLabel and ticketFieldsOf on the website; built-in fields are shown
/// from the ticket itself).
List<(String, String)> formAnswers(Object? ticketForm, Object? answers) {
  // events.ticket_form is the list of fields; a session form is `{ member: [...] }`.
  final member = ticketForm is List ? ticketForm : (ticketForm is Map ? ticketForm['member'] : null);
  final event = answers is Map ? answers['event'] : null;
  if (member is! List || event is! Map) return const [];
  final out = <(String, String)>[];
  for (final f in member) {
    if (f is! Map || f['builtin'] == true) continue;
    final v = event[f['id']];
    if (v == null || v == '') continue;
    final type = f['type'];
    final text = switch (v) {
      final List<Object?> l => l.join(', '),
      'yes' when type == 'yes_no' => 'Yes',
      'no' when type == 'yes_no' => 'No',
      _ when type == 'file' => 'File attached',
      _ => '$v',
    };
    out.add(('${f['label'] ?? 'Answer'}', text));
  }
  return out;
}

/// ORG-13 one attendee (design 96): ticket, buyer, answers, and manual
/// check-in (or undo a gate check-in made by mistake, D-093).
class AttendeeDetailScreen extends ConsumerStatefulWidget {
  const AttendeeDetailScreen({super.key, required this.society, required this.event, required this.ticketId});
  final String society;
  final String event;
  final String ticketId;

  @override
  ConsumerState<AttendeeDetailScreen> createState() => _AttendeeDetailScreenState();
}

class _AttendeeDetailScreenState extends ConsumerState<AttendeeDetailScreen> {
  bool _busy = false;

  /// The result of a check-in or undo here, before the list reloads.
  OrgAttendee? _local;

  Future<void> _checkIn(String orgSlug, OrgEvent e, OrgAttendee a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Check in ${a.name}?'),
        content: Text('${a.type}${a.requiresCard ? '\nCheck their student card first.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Check in')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(e, () async {
      final res = await ref.read(orgActionsProvider).run('attendees.checkIn', [orgSlug, a.id]);
      final d = res.data;
      final at = d is Map && d['at'] is String ? DateTime.tryParse(d['at'] as String) : DateTime.now();
      _local = a.copyWith(status: 'checked_in', checkedInAt: at, method: 'manual');
      unawaited(HapticFeedback.mediumImpact());
      return '${a.name} checked in.';
    });
  }

  Future<void> _undo(String orgSlug, OrgEvent e, OrgAttendee a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Undo the check-in?'),
        content: Text('${a.name} can be scanned at the gate again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Undo')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(e, () async {
      final res = await ref.read(orgActionsProvider).run('attendees.undoCheckIn', [orgSlug, a.id]);
      _local = a.copyWith(status: 'valid', atGate: false);
      return res.message ?? 'Undone.';
    });
  }

  Future<void> _run(OrgEvent e, Future<String> Function() job) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final msg = await job();
      messenger.showSnackBar(SnackBar(content: Text(msg)));
      ref
        ..invalidate(attendeesProvider(e.id))
        ..invalidate(eventHubProvider((society: widget.society, event: widget.event)));
    } on Object catch (err) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(err))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(orgEventProvider((society: widget.society, event: widget.event)));
    final data = ev.value;
    final list = data == null ? null : ref.watch(attendeesProvider(data.event.id));
    OrgAttendee? found;
    for (final x in list?.value ?? const <OrgAttendee>[]) {
      if (x.id == widget.ticketId) found = x;
    }
    final a = _local ?? found;
    if (data == null || a == null) {
      final err = ev.error ?? list?.error;
      return Scaffold(
        appBar: const TAppBar(title: 'Attendee', center: true),
        body: err != null
            ? MessageView(icon: Icons.error_outline, title: 'Could not load this ticket', body: actionError(err))
            : (list?.hasValue ?? false)
            ? const MessageView(icon: Icons.search_off, title: 'Ticket not found')
            : const Padding(padding: EdgeInsets.all(20), child: SkeletonList()),
      );
    }
    final e = data.event;
    final t = context.tokens;
    final now = DateTime.now();
    final canCheckIn = e.isLive && !now.isAfter(e.endsAt.add(const Duration(hours: 6)));
    final answers = formAnswers(e.ticketForm, a.answers);

    Widget row(String label, String value, {Color? color, bool mono = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: mono
                  ? monoStyle(size: 14, color: color ?? context.colors.onSurface)
                  : context.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );

    Widget card(String title, List<Widget> rows) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: context.text.titleSmall),
            const SizedBox(height: 6),
            ...rows,
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: const TAppBar(title: 'Attendee', center: true),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          TCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(a.name, style: context.text.headlineSmall),
                      const SizedBox(height: 4),
                      Text(
                        [
                          if (a.isPaper) a.serial ?? a.code else a.code,
                          if (a.orderRef != null) 'Order ${a.orderRef}',
                        ].join(' · '),
                        style: monoStyle(size: 13, color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                attendeePill(a),
              ],
            ),
          ),
          const SizedBox(height: 14),
          card('Ticket info', [
            row('Ticket type', a.type),
            row('Channel', a.isPaper ? 'Paper ticket' : 'Online · Verified'),
            if (a.requiresCard) row('Student card', 'Required at gate', color: t.success),
            if (a.isIn) ...[
              row('Checked in', a.checkedInAt == null ? 'Yes' : formatShortDateTime(a.checkedInAt!)),
              if (a.checkedInBy != null) row('By', a.checkedInBy!),
              if (a.method != null) row('How', a.method == 'manual' ? 'By hand (attendee list)' : 'QR scan'),
            ],
          ]),
          card('Contact', [
            if (a.university?.isNotEmpty ?? false) row('University', a.university!),
            row('Mobile', a.phone == null || a.phone!.isEmpty ? '-' : formatPhone(a.phone)),
            if (a.email != null) row('Email', a.email!),
          ]),
          if (answers.isNotEmpty) card('Form answers', [for (final (l, v) in answers) row(l, v)]),
          Text(
            'Phone numbers and emails are private to your team.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ],
      ),
      bottomNavigationBar: !canCheckIn
          ? null
          : a.status == 'valid'
          ? BottomActionBar(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _busy ? null : () => _checkIn(data.org.slug, e, a),
                child: Text(_busy ? 'Checking in…' : 'Check in manually'),
              ),
            )
          : a.isIn && a.atGate
          ? BottomActionBar(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                onPressed: _busy ? null : () => _undo(data.org.slug, e, a),
                icon: const Icon(Icons.undo),
                label: const Text('Undo gate check-in'),
              ),
            )
          : null,
    );
  }
}
