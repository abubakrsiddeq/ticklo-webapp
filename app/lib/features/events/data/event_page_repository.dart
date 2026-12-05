import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/events/domain/ambassador_info.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';

/// Card columns plus what the page needs. `organizations` may appear only once
/// in a select (PostgREST refuses it twice), so its status columns are listed here.
const _eventPageSelect = '''
  id, slug, name, poster_url, venue, starts_at, ends_at, status, visibility, format,
  description, max_tickets_per_order, sales_paused_at,
  organizations!inner ( id, slug, name, logo_url, university_id, status, deleted_at,
    universities ( id, name, short_name, city ) ),
  ticket_types ( price_paisa, early_price_paisa, early_until )
''';

/// The event page (same data as getEventPage in web/lib/queries/public.ts),
/// plus the visitor's own waitlist places and ambassador status. Joining a
/// waitlist or applying as an ambassador calls the same Postgres functions as
/// the website; they check everything again.
class EventPageRepository {
  EventPageRepository(this._db);
  final SupabaseClient _db;

  Future<EventPage?> load(String eventId) async {
    final row = await _db.from('events').select(_eventPageSelect).eq('id', eventId).maybeSingle();
    if (row == null) return null;
    final loggedIn = _db.auth.currentUser != null;

    final (types, availability, schedule, access, ambassador, waitlist) = await (
      _db
          .from('ticket_types')
          .select(
            'id, name, description, price_paisa, early_price_paisa, early_until, requires_student_card, '
            'sale_starts_at, sale_ends_at, all_sessions, registration_session_id',
          )
          .eq('event_id', eventId)
          .order('sort_order')
          .order('created_at'),
      _db.rpc<List<dynamic>>('event_availability', params: {'p_event_id': eventId}),
      _db.rpc<List<dynamic>>('event_schedule', params: {'p_event_id': eventId}),
      _db
          .from('ticket_type_sessions')
          .select('ticket_type_id, session_id, ticket_types!inner ( event_id )')
          .eq('ticket_types.event_id', eventId),
      _db.rpc<dynamic>('event_ambassador_info', params: {'p_event_id': eventId}).catchError((_) => null),
      loggedIn ? _db.rpc<List<dynamic>>('my_waitlist').catchError((_) => <dynamic>[]) : Future.value(<dynamic>[]),
    ).wait;

    final remaining = {
      for (final a in availability.cast<Map<String, dynamic>>())
        a['ticket_type_id'] as String: (a['remaining'] as num?)?.toInt() ?? 0,
    };
    final sessionIdsOf = <String, List<String>>{};
    for (final a in access.cast<Map<String, dynamic>>()) {
      sessionIdsOf.putIfAbsent(a['ticket_type_id'] as String, () => []).add(a['session_id'] as String);
    }
    final org = row['organizations'] as Map<String, dynamic>;
    final event = EventSummary.fromJson(row);
    return EventPage(
      event: event,
      description: row['description'] as String?,
      maxPerOrder: (row['max_tickets_per_order'] as num?)?.toInt() ?? 10,
      paused: row['sales_paused_at'] != null || org['status'] == 'suspended' || org['deleted_at'] != null,
      ticketTypes: [
        for (final t in types)
          if (t['registration_session_id'] == null)
            EventTicketType.fromRow(
              t,
              remaining: remaining[t['id']] ?? 0,
              sessionIds: sessionIdsOf[t['id']] ?? const [],
            ),
      ],
      sessions: schedule.cast<Map<String, dynamic>>().map(FestivalSession.fromRow).toList()
        ..sort((a, b) => a.startsAt.compareTo(b.startsAt)),
      ambassador: ambassador is Map<String, dynamic> ? AmbassadorInfo.fromJson(ambassador) : null,
      waitlist: [
        for (final w in waitlist.cast<Map<String, dynamic>>())
          if (w['event_slug'] == event.slug && w['org_slug'] == event.society.slug) WaitlistEntry.fromRow(w),
      ],
    );
  }

  /// D-071: join the line for a sold-out ticket or a full competition.
  Future<void> joinWaitlist({String? ticketTypeId, String? sessionId}) =>
      _db.rpc<dynamic>('join_waitlist', params: {'p_ticket_type_id': ticketTypeId, 'p_session_id': sessionId});

  Future<void> leaveWaitlist(String entryId) => _db.rpc<void>('leave_waitlist', params: {'p_entry_id': entryId});

  Future<List<WaitlistEntry>> myWaitlist() async {
    final rows = await _db.rpc<List<dynamic>>('my_waitlist');
    return rows.cast<Map<String, dynamic>>().map(WaitlistEntry.fromRow).toList();
  }

  /// The event id behind a waitlist place (my_waitlist returns slugs).
  Future<String?> eventIdOf(String orgSlug, String eventSlug) async {
    final row = await _db
        .from('events')
        .select('id, organizations!inner ( slug )')
        .eq('slug', eventSlug)
        .eq('organizations.slug', orgSlug)
        .maybeSingle();
    return row?['id'] as String?;
  }

  /// D-132: the session behind a website link (`/s/<slug or id>`, `/register/<id>`).
  Future<({String id, bool isCompetition})?> sessionOf(String eventId, String slugOrId) async {
    final isId = RegExp(r'^[0-9a-f-]{36}$').hasMatch(slugOrId);
    final row = await _db
        .from('event_sessions')
        .select('id, kind')
        .eq('event_id', eventId)
        .eq(isId ? 'id' : 'slug', slugOrId)
        .maybeSingle();
    return row == null ? null : (id: row['id'] as String, isCompetition: row['kind'] == 'competition');
  }

  /// AMB-03 (D-132): count an ambassador link opened in the app. Best effort, like the website.
  Future<void> trackReferralClick(String eventId, String code) =>
      _db.rpc<void>('track_referral_click', params: {'p_event_id': eventId, 'p_code': code});

  /// AMB-11: "Become an ambassador" (the society accepts or declines).
  Future<void> applyAmbassador(String eventId, String? message) =>
      _db.rpc<dynamic>('apply_ambassador', params: {'p_event_id': eventId, 'p_message': message});
}

/// Turns a Postgres error ("TL:CODE" + detail) into the sentence to show.
String friendlyDbError(Object e, {String fallback = 'Something went wrong. Please try again.'}) {
  if (e is PostgrestException) {
    final detail = e.details;
    if (detail is String && detail.trim().isNotEmpty) return detail;
    if (e.message.startsWith('TL:')) return fallback;
    if (e.code == 'PGRST301' || e.code == '401') return 'Please log in again.';
  }
  return fallback;
}

final eventPageRepositoryProvider = Provider((ref) => EventPageRepository(ref.watch(supabaseClientProvider)));

final myWaitlistProvider = FutureProvider.autoDispose<List<WaitlistEntry>>((ref) async {
  if (ref.watch(supabaseClientProvider).auth.currentUser == null) return const [];
  return ref.watch(eventPageRepositoryProvider).myWaitlist();
});

final eventPageProvider = FutureProvider.autoDispose.family<EventPage?, String>((ref, id) {
  return ref.watch(eventPageRepositoryProvider).load(id);
});
