import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';

/// Someone on the society team (org_team RPC).
class TeamPerson {
  const TeamPerson({required this.userId, required this.name, required this.role, this.email, this.phone});
  final String userId;
  final String name;
  final String role;
  final String? email;
  final String? phone;

  factory TeamPerson.fromRow(Map<String, dynamic> r) => TeamPerson(
    userId: r['user_id'] as String,
    name: (r['full_name'] as String?) ?? (r['email'] as String?) ?? 'Team member',
    role: r['role'] as String? ?? 'member',
    email: r['email'] as String?,
    phone: r['phone'] as String?,
  );
}

/// A gate volunteer added to this event (event_staff).
class StaffAssignment {
  const StaffAssignment({required this.userId, required this.expiresAt, required this.sessionIds});
  final String userId;
  final DateTime? expiresAt;

  /// Doors they may scan; empty means every door.
  final List<String> sessionIds;
}

/// Everything the event's overview needs (same reads as the website's page).
class EventHub {
  const EventHub({
    required this.org,
    required this.event,
    required this.stats,
    required this.sessions,
    required this.hasPrinted,
    required this.steps,
    required this.team,
    required this.staff,
    required this.sessionCount,
  });

  final Org org;
  final OrgEvent event;
  final EventStats stats;
  final List<SessionStats> sessions;
  final bool hasPrinted;

  /// Only while the event is a draft or with TickLO.
  final List<SetupStep>? steps;
  final List<TeamPerson> team;
  final List<StaffAssignment> staff;
  final int sessionCount;

  /// FES-15: Schedule shows for festivals, competitions, and events that already have sessions.
  bool get showSchedule => event.format != 'single' || sessionCount > 0;

  /// Gate access ends 6 hours after the event (same window as the website).
  bool scanWindowOpen(DateTime now) => event.isLive && !now.isAfter(event.endsAt.add(const Duration(hours: 6)));
}

class EventHubRepository {
  EventHubRepository(this._db);
  final SupabaseClient _db;

  Future<OrgEvent?> eventOf(Org org, String eventSlug) async {
    final row = await _db
        .from('events')
        .select(OrgEvent.hubSelect)
        .eq('org_id', org.id)
        .eq('slug', eventSlug)
        .maybeSingle();
    return row == null ? null : OrgEvent.fromRow(row);
  }

  Future<EventHub> hub(Org org, OrgEvent event) async {
    final stage = eventStage(event, DateTime.now());
    final needSteps = stage == EventStage.setup || stage == EventStage.review;
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('event_stats', params: {'p_event_id': event.id}),
      _db.rpc<Object?>('org_team', params: {'p_org_id': org.id}),
      _db.from('event_staff').select('user_id, expires_at, session_ids').eq('event_id', event.id),
      _db.rpc<Object?>('session_stats', params: {'p_event_id': event.id}),
      _db.rpc<Object?>('event_has_printed', params: {'p_event_id': event.id}),
      _db.from('event_sessions').select('id, kind, pass_access').eq('event_id', event.id),
      if (needSteps) ...[
        _db
            .from('ticket_types')
            .select('id, price_paisa, all_sessions, registration_session_id')
            .eq('event_id', event.id),
        _db.from('event_payment_accounts').select('payment_account_id').eq('event_id', event.id),
      ],
    ]);
    List<Map<String, dynamic>> rows(Object? v) =>
        v is List ? [for (final x in v) Map<String, dynamic>.from(x as Map)] : const [];

    final sessionRows = rows(r[5]);
    List<SetupStep>? steps;
    if (needSteps) {
      final types = [
        for (final t in rows(r[6]))
          (
            id: t['id'] as String,
            pricePaisa: (t['price_paisa'] as num?)?.toInt() ?? 0,
            allSessions: t['all_sessions'] == true,
            forRegistration: t['registration_session_id'] != null,
          ),
      ];
      final oneSession = [
        for (final t in types)
          if (!t.forRegistration && !t.allSessions) t.id,
      ];
      var opened = <String>{};
      if (event.isFestival && oneSession.isNotEmpty) {
        final o = await _db.from('ticket_type_sessions').select('session_id').inFilter('ticket_type_id', oneSession);
        opened = {for (final x in o) x['session_id'] as String};
      }
      steps = setupSteps(
        format: event.format,
        status: event.status,
        types: types,
        sessions: [
          for (final s in sessionRows)
            (id: s['id'] as String, kind: s['kind'] as String? ?? 'other', passAccess: s['pass_access'] == true),
        ],
        accounts: rows(r[7]).length,
        opened: opened,
      );
    }

    return EventHub(
      org: org,
      event: event,
      stats: EventStats.fromJson(r[0]),
      team: [for (final t in rows(r[1])) TeamPerson.fromRow(t)],
      staff: [
        for (final s in rows(r[2]))
          StaffAssignment(
            userId: s['user_id'] as String,
            expiresAt: s['expires_at'] is String ? DateTime.parse(s['expires_at'] as String) : null,
            sessionIds: [for (final x in (s['session_ids'] as List?) ?? const []) x as String],
          ),
      ],
      sessions: [for (final s in rows(r[3])) SessionStats.fromJson(s)],
      hasPrinted: r[4] == true,
      steps: steps,
      sessionCount: sessionRows.length,
    );
  }
}

final eventHubRepositoryProvider = Provider((ref) => EventHubRepository(ref.watch(supabaseClientProvider)));

/// An event of a society I run, by the website's slugs.
typedef EventKey = ({String society, String event});

/// The event itself (light: header, menu, sub pages).
final orgEventProvider = FutureProvider.autoDispose.family<({Org org, OrgEvent event}), EventKey>((ref, k) async {
  final org = await ref.watch(orgProvider(k.society).future);
  if (org == null) throw const OrgNotAllowed();
  final event = await ref.watch(eventHubRepositoryProvider).eventOf(org, k.event);
  if (event == null) throw const EventNotFound();
  return (org: org, event: event);
});

/// The event's overview: stats, sessions, setup steps, gate volunteers.
final eventHubProvider = FutureProvider.autoDispose.family<EventHub, EventKey>((ref, k) async {
  final e = await ref.watch(orgEventProvider(k).future);
  return ref.watch(eventHubRepositoryProvider).hub(e.org, e.event);
});

class EventNotFound implements Exception {
  const EventNotFound();
}
