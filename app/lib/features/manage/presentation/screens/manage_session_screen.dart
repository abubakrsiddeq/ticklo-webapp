import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/manage/data/manage_repository.dart';
import 'package:ticklo/features/manage/domain/managed_session.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// FES-12 one session I run: attendees with check-in, their answers, teams
/// (accept / decline) and results for competitions.
class ManageSessionScreen extends ConsumerStatefulWidget {
  const ManageSessionScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  ConsumerState<ManageSessionScreen> createState() => _ManageSessionScreenState();
}

class _ManageSessionScreenState extends ConsumerState<ManageSessionScreen> {
  int _tab = 0;
  String _q = '';

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _checkIn(SessionAttendee a) async {
    final problem = await ref.read(manageRepositoryProvider).checkIn(sessionId: widget.sessionId, ticketId: a.ticketId);
    ref.invalidate(sessionAttendeesProvider(widget.sessionId));
    _toast(problem ?? '${a.name} checked in.');
  }

  Future<void> _decide(SessionTeam t, bool approve) async {
    String? reason;
    if (!approve) {
      final c = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('Decline ${t.teamName}?'),
          content: TextField(
            controller: c,
            maxLength: 500,
            decoration: const InputDecoration(hintText: 'Reason (the team sees it)'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('Decline')),
          ],
        ),
      );
      if (reason == null) return;
    }
    final problem = await ref
        .read(manageRepositoryProvider)
        .decide(sessionId: widget.sessionId, registrationId: t.id, approve: approve, reason: reason);
    ref.invalidate(sessionTeamsProvider(widget.sessionId));
    _toast(
      problem ?? (approve ? 'Team accepted. They have been emailed to pay.' : 'Team declined. They have been emailed.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessions = ref.watch(managedSessionsProvider).value ?? const <ManagedSession>[];
    final s = sessions.where((x) => x.id == widget.sessionId).firstOrNull;
    final attendees = ref.watch(sessionAttendeesProvider(widget.sessionId));
    final competition = s?.isCompetition ?? false;
    final teams = competition ? ref.watch(sessionTeamsProvider(widget.sessionId)) : null;
    final doors = s == null ? null : ref.watch(scanDoorsProvider(s.eventId)).value;
    final canScan = doors?.session(widget.sessionId) != null;
    final tabs = competition ? const ['Attendees', 'Teams', 'Results'] : const ['Attendees', 'Answers'];
    final list = attendees.value ?? const [];
    final checked = list.where((a) => a.checkedInAt != null).length;

    return Scaffold(
      appBar: TAppBar(
        title: s?.name ?? 'Session',
        subtitle: s == null ? null : '${s.eventName} · ${formatShortDateTime(s.startsAt)}',
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(sessionAttendeesProvider(widget.sessionId));
          if (competition) ref.invalidate(sessionTeamsProvider(widget.sessionId));
        },
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: _Stat(value: '${list.length}', label: 'Tickets'),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _Stat(value: '$checked', label: 'Checked in', green: true),
                ),
                if (competition) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stat(value: '${teams?.value?.length ?? 0}', label: 'Teams'),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            if (canScan && s != null)
              FilledButton.icon(
                onPressed: () => context.push(AppRoutes.scanner(s.eventId, sessionId: widget.sessionId)),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Let people in at this door'),
              )
            else
              Text(
                'To scan at this door, ask the organizer for gate access. The check-in list below still works.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            const SizedBox(height: 16),
            SegmentedTabs(
              labels: tabs,
              selected: _tab.clamp(0, tabs.length - 1),
              onChanged: (i) => setState(() => _tab = i),
            ),
            const SizedBox(height: 14),
            if (_tab == 0) ...[
              TextField(
                decoration: const InputDecoration(
                  hintText: 'Search name, code or phone',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
              ),
              const SizedBox(height: 10),
              if (attendees.isLoading) const Center(child: CircularProgressIndicator()),
              if (attendees.hasError) const Text('Could not load the list. Pull to refresh.'),
              for (final a in list.where(
                (a) =>
                    _q.isEmpty ||
                    a.name.toLowerCase().contains(_q) ||
                    a.code.toLowerCase().contains(_q) ||
                    (a.serial ?? '').toLowerCase().contains(_q) ||
                    (a.phone ?? '').contains(_q),
              ))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TCard(
                    padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(a.name, style: context.text.titleSmall),
                              Text(
                                '${a.ticketType} · ${a.serial != null ? 'Printed ${a.serial}' : a.code}',
                                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                        if (a.cancelled)
                          const Pill('Cancelled', tone: PillTone.danger, dense: true)
                        else if (a.checkedInAt != null)
                          Pill('In at ${formatTime(a.checkedInAt!)}', tone: PillTone.success, dense: true)
                        else
                          FilledButton(
                            style: FilledButton.styleFrom(minimumSize: const Size(84, 38)),
                            onPressed: () => _checkIn(a),
                            child: const Text('Check in'),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
            if (_tab == 1 && !competition)
              for (final a in list.where((a) => a.answers.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(a.name, style: context.text.titleSmall),
                        const SizedBox(height: 4),
                        for (final e in _flatAnswers(a.answers)) Text(e, style: context.text.bodySmall),
                      ],
                    ),
                  ),
                ),
            if (_tab == 1 && competition) ...[
              if (teams?.isLoading ?? false) const Center(child: CircularProgressIndicator()),
              for (final t in teams?.value ?? const <SessionTeam>[])
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(t.teamName, style: context.text.titleMedium)),
                            Pill(
                              switch (t.status) {
                                'approved' => t.orderStatus == 'approved' ? 'Paid' : 'Accepted',
                                'rejected' => 'Declined',
                                'withdrawn' => 'Withdrawn',
                                _ => 'Waiting',
                              },
                              tone: switch (t.status) {
                                'approved' => PillTone.success,
                                'rejected' => PillTone.danger,
                                'withdrawn' => PillTone.neutral,
                                _ => PillTone.warning,
                              },
                              dense: true,
                            ),
                          ],
                        ),
                        Text(t.members.join(', '), style: context.text.bodySmall),
                        if (t.leaderName != null)
                          Text(
                            'Lead: ${t.leaderName}${t.leaderPhone != null ? ' · ${t.leaderPhone}' : ''}',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        if (t.tickets > 0)
                          Text('${t.checkedIn} of ${t.tickets} checked in', style: context.text.bodySmall),
                        if (t.status == 'pending') ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(onPressed: () => _decide(t, false), child: const Text('Decline')),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton(onPressed: () => _decide(t, true), child: const Text('Accept')),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
            if (_tab == 2 && competition)
              _ResultsEditor(sessionId: widget.sessionId, eventId: s?.eventId, teams: teams?.value ?? const []),
          ],
        ),
      ),
    );
  }

  List<String> _flatAnswers(Map<String, dynamic> answers) {
    final out = <String>[];
    void walk(Object? v, String prefix) {
      if (v is Map) {
        for (final e in v.entries) {
          walk(e.value, e.key == 'event' || RegExp(r'^[0-9a-f-]{36}$').hasMatch('${e.key}') ? prefix : '${e.key}');
        }
      } else if (v is List) {
        out.add('$prefix: ${v.join(', ')}');
      } else if (v != null) {
        out.add('$prefix: $v');
      }
    }

    walk(answers, '');
    return out;
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.green = false});
  final String value;
  final String label;
  final bool green;

  @override
  Widget build(BuildContext context) => TCard(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(value, style: context.text.headlineSmall?.copyWith(color: green ? context.colors.primary : null)),
        Text(label, style: context.text.bodySmall),
      ],
    ),
  );
}

/// FES-13: 1st / 2nd / 3rd (or own labels) linked to teams, save or publish.
class _ResultsEditor extends ConsumerStatefulWidget {
  const _ResultsEditor({required this.sessionId, required this.eventId, required this.teams});
  final String sessionId;
  final String? eventId;
  final List<SessionTeam> teams;

  @override
  ConsumerState<_ResultsEditor> createState() => _ResultsEditorState();
}

class _ResultsEditorState extends ConsumerState<_ResultsEditor> {
  final _rows = [
    for (final l in ['1st', '2nd', '3rd']) (label: TextEditingController(text: l), team: ValueNotifier<String?>(null)),
  ];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (widget.eventId != null) {
      ref.read(eventPageProvider(widget.eventId!).future).then((p) {
        final s = p?.sessions.where((x) => x.id == widget.sessionId).firstOrNull;
        if (s == null || !mounted) return;
        for (var i = 0; i < s.results.length && i < _rows.length; i++) {
          _rows[i].label.text = s.results[i].label;
          _rows[i].team.value = widget.teams.where((t) => t.teamName == s.results[i].name).firstOrNull?.id;
        }
        setState(() {});
      });
    }
  }

  Future<void> _save(bool publish) async {
    setState(() => _busy = true);
    final results = [
      for (final r in _rows)
        if (r.team.value != null)
          {
            'label': r.label.text.trim(),
            'name': widget.teams.firstWhere((t) => t.id == r.team.value).teamName,
            'registration_id': r.team.value,
          },
    ];
    final problem = await ref
        .read(manageRepositoryProvider)
        .saveResults(sessionId: widget.sessionId, results: results, publish: publish);
    if (widget.eventId != null) ref.invalidate(eventPageProvider(widget.eventId!));
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          problem ?? (publish ? 'Results published on the event page.' : 'Results saved (not public yet).'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final teams = widget.teams.where((t) => t.status == 'approved').toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (teams.isEmpty)
          Text('Accepted teams show here to pick winners.', style: context.text.bodyMedium)
        else
          for (final r in _rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: TextField(controller: r.label, decoration: const InputDecoration(isDense: true)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ValueListenableBuilder(
                      valueListenable: r.team,
                      builder: (_, value, _) => DropdownButtonFormField<String>(
                        initialValue: value,
                        isExpanded: true,
                        hint: const Text('Choose team'),
                        items: [for (final t in teams) DropdownMenuItem(value: t.id, child: Text(t.teamName))],
                        onChanged: (v) => r.team.value = v,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(onPressed: _busy ? null : () => _save(false), child: const Text('Save')),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton(onPressed: _busy ? null : () => _save(true), child: const Text('Publish')),
            ),
          ],
        ),
      ],
    );
  }
}
