import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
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
import 'package:ticklo/features/organize/domain/session_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/session_editor_screen.dart';

/// FES-15 Schedule (design 83): the sessions and competitions inside a
/// festival or competition event, by day, with what still blocks them.
class OrgScheduleScreen extends ConsumerWidget {
  const OrgScheduleScreen({super.key, required this.society, required this.event, this.add});
  final String society;
  final String event;

  /// `competition` right after a competition event is created: open its form.
  final String? add;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (society: society, event: event);
    final ev = ref.watch(orgEventProvider(key));
    final e = ev.value;
    final data = e == null ? null : ref.watch(scheduleProvider(e.event.id));
    if (e == null || data?.value == null) {
      final err = ev.error ?? data?.error;
      return Scaffold(
        appBar: const TAppBar(title: 'Schedule', center: true),
        body: err != null
            ? MessageView(icon: Icons.error_outline, title: 'Could not load the schedule', body: actionError(err))
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    return _ScheduleView(eventKey: key, org: e.org, event: e.event, data: data!.value!, add: add);
  }
}

class _ScheduleView extends ConsumerStatefulWidget {
  const _ScheduleView({required this.eventKey, required this.org, required this.event, required this.data, this.add});
  final EventKey eventKey;
  final Org org;
  final OrgEvent event;
  final ScheduleData data;
  final String? add;

  @override
  ConsumerState<_ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends ConsumerState<_ScheduleView> {
  bool get _editable => widget.event.status != 'cancelled';

  @override
  void initState() {
    super.initState();
    if (widget.add == 'competition' && _editable && widget.data.sessions.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open(startKind: 'competition');
      });
    }
  }

  void _refresh() {
    final k = widget.eventKey;
    ref
      ..invalidate(scheduleProvider(widget.event.id))
      ..invalidate(editorTicketsProvider(widget.event.id))
      ..invalidate(eventHubProvider(k))
      ..invalidate(orgHomeProvider(k.society));
  }

  Future<void> _open({ScheduleSession? session, String? startKind}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => SessionEditorScreen(
          org: widget.org,
          event: widget.event,
          data: widget.data,
          session: session,
          startKind: startKind ?? (widget.event.isCompetition ? 'competition' : 'workshop'),
        ),
      ),
    );
    if (saved ?? false) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final data = widget.data;
    final sessions = data.sessions;
    final firstDay = sessions.isEmpty ? null : _dayOf(sessions.first.startsAt);
    final days = <DateTime, List<ScheduleSession>>{};
    for (final s in sessions) {
      days.putIfAbsent(_dayOf(s.startsAt), () => []).add(s);
    }
    final issues = sessions.where((s) => (s.posterUrl?.isEmpty ?? true) || data.noWayIn(s)).length;
    return Scaffold(
      appBar: TAppBar(
        title: event.isCompetition ? 'Competitions' : 'Schedule',
        subtitle: event.name,
        center: true,
        actions: [
          if (_editable)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => _open(),
              child: Text(event.isCompetition ? '+ Add' : '+ Session'),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _refresh();
          await ref.read(scheduleProvider(event.id).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Text(
              'Sessions fit between ${formatShortDateTime(event.startsAt)} and ${formatShortDateTime(event.endsAt)}.',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            if (issues > 0) ...[
              const SizedBox(height: 10),
              Pill(
                issues == 1 ? '1 session needs attention' : '$issues sessions need attention',
                tone: PillTone.danger,
                icon: Icons.error_outline,
              ),
            ],
            const SizedBox(height: 14),
            if (sessions.isEmpty)
              TCard(
                child: Column(
                  children: [
                    Icon(Icons.event_note_outlined, size: 36, color: context.colors.primary),
                    const SizedBox(height: 8),
                    Text(
                      event.isCompetition ? 'Add your first competition' : 'Add the first session',
                      style: context.text.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      event.isCompetition
                          ? 'Set the team size, the fee and the registration form.'
                          : 'Concerts, workshops, talks and competitions, each with its own time and place.',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    if (_editable) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (!event.isCompetition)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                              onPressed: () => _open(startKind: 'concert'),
                              icon: const Icon(Icons.add),
                              label: const Text('Session'),
                            ),
                          if (event.isCompetition)
                            FilledButton.icon(
                              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                              onPressed: () => _open(startKind: 'competition'),
                              icon: const Icon(Icons.emoji_events_outlined),
                              label: const Text('Competition'),
                            )
                          else
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                              onPressed: () => _open(startKind: 'competition'),
                              icon: const Icon(Icons.emoji_events_outlined),
                              label: const Text('Competition'),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              )
            else
              for (final MapEntry(key: day, value: list) in days.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Day ${day.difference(firstDay!).inDays + 1} · ${DateFormat('EEE, MMM d', 'en_US').format(day)}',
                    style: context.text.titleSmall?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ),
                for (final s in list)
                  _SessionCard(
                    session: s,
                    data: data,
                    eventVenue: event.venue,
                    onTap: _editable ? () => _open(session: s) : null,
                  ),
                const SizedBox(height: 6),
              ],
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

/// The Pakistan calendar day of an instant.
DateTime _dayOf(DateTime utc) {
  final p = toPkt(utc);
  return DateTime(p.year, p.month, p.day);
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.data, required this.eventVenue, required this.onTap});
  final ScheduleSession session;
  final ScheduleData data;
  final String? eventVenue;
  final VoidCallback? onTap;

  String _access() {
    final s = session;
    if (s.isCompetition) {
      final fee = s.feePaisa == 0
          ? 'Free entry'
          : '${formatPkr(s.feePaisa)} ${s.teamMax > 1 && s.feeMode == 'per_member' ? 'per member' : (s.teamMax > 1 ? 'per team' : 'per person')}';
      return [fee, if (s.needsApproval) 'Shortlist first', if (s.taken > 0) '${s.taken} registered'].join(' · ');
    }
    final t = data.ticketsOf(s.id);
    return [
      if (s.passAccess && data.passes.isNotEmpty) 'Pass holders',
      for (final x in t.all) '${formatPkr(x.pricePaisa, freeLabel: 'Free')} ticket',
    ].join(' + ');
  }

  @override
  Widget build(BuildContext context) {
    final s = session;
    final noPoster = s.posterUrl?.isEmpty ?? true;
    final noWay = data.noWayIn(s);
    final where = (s.venue?.isNotEmpty ?? false) ? s.venue! : (eventVenue ?? '');
    final seats = s.isCompetition
        ? [
            if (s.teamMax > 1) 'Teams of ${s.teamMin}-${s.teamMax}' else 'Individuals',
            if (s.capacity != null) '${s.capacity} ${s.teamMax > 1 ? 'teams' : 'places'}',
          ].join(' · ')
        : (s.capacity == null ? 'No seat limit' : '${s.capacity} seats');
    final access = _access();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TCard(
        onTap: onTap,
        borderColor: noPoster || noWay ? context.colors.error.withValues(alpha: 0.5) : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Pill(sessionKindLabel(s.kind), tone: s.isCompetition ? PillTone.info : PillTone.success, dense: true),
                if (!s.listed) ...[
                  const SizedBox(width: 6),
                  const Pill('Not listed', dense: true),
                ],
                const Spacer(),
                if (onTap != null) Icon(Icons.edit_outlined, size: 20, color: context.colors.onSurfaceVariant),
              ],
            ),
            const SizedBox(height: 8),
            Text(s.name, style: context.text.titleMedium),
            const SizedBox(height: 2),
            Text(
              [formatTime(s.startsAt), if (where.isNotEmpty) where, seats].join(' · '),
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
            if (access.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(access, style: context.text.bodySmall?.copyWith(color: context.colors.primary)),
            ],
            if (noPoster || noWay) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (noPoster) const Pill('Poster missing', tone: PillTone.warning, dense: true),
                  if (noWay) const Pill('No way in', tone: PillTone.danger, dense: true),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
