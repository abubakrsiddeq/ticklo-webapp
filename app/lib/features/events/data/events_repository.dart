import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/events/domain/announcement.dart';
import 'package:ticklo/features/events/domain/event_details.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/domain/ticket_type.dart';

const eventCardSelect = '''
  id, slug, name, poster_url, venue, starts_at, ends_at, status, visibility, format,
  organizations!inner ( id, slug, name, logo_url, university_id, universities ( id, name, short_name, city ) ),
  ticket_types ( price_paisa, early_price_paisa, early_until )
''';

/// Filters of the Explore search (same as the web's /events page, D-070).
class EventFilters {
  const EventFilters({this.search = '', this.universityId, this.type = '', this.past = false});

  final String search;
  final String? universityId;

  /// '' all, 'festival', 'competition', or a session kind ('workshop', 'concert').
  final String type;
  final bool past;

  bool get sessionsOnly => type == 'workshop' || type == 'concert';
  bool get isEmpty => search.trim().isEmpty && universityId == null && type.isEmpty && !past;

  EventFilters copyWith({
    String? search,
    String? universityId,
    bool clearUniversity = false,
    String? type,
    bool? past,
  }) => EventFilters(
    search: search ?? this.search,
    universityId: clearUniversity ? null : (universityId ?? this.universityId),
    type: type ?? this.type,
    past: past ?? this.past,
  );

  @override
  bool operator ==(Object other) =>
      other is EventFilters &&
      other.search == search &&
      other.universityId == universityId &&
      other.type == type &&
      other.past == past;

  @override
  int get hashCode => Object.hash(search, universityId, type, past);
}

/// Reads public events straight from Supabase. Row Level Security already
/// hides drafts, private events and unapproved societies; the filters below
/// match listPublicEvents in web/lib/queries/public.ts.
class EventsRepository {
  EventsRepository(this._db);

  final SupabaseClient _db;

  Future<List<EventSummary>> upcoming({String search = ''}) => list(EventFilters(search: search));

  Future<List<EventSummary>> list(EventFilters f, {int limit = 50}) async {
    if (f.sessionsOnly) return const [];
    final now = DateTime.now().toUtc().toIso8601String();
    var query = _db
        .from('events')
        .select(eventCardSelect)
        .inFilter('status', ['published', 'cancelled'])
        .eq('visibility', 'public')
        .eq('organizations.status', 'approved')
        .isFilter('organizations.deleted_at', null);
    query = f.past ? query.lt('ends_at', now) : query.gte('ends_at', now);
    final q = cleanSearch(f.search);
    if (q.isNotEmpty) query = query.ilike('name', '%$q%');
    if (f.universityId != null) query = query.eq('organizations.university_id', f.universityId!);
    if (f.type == 'festival' || f.type == 'competition') query = query.eq('format', f.type);
    final rows = await query.order('starts_at', ascending: !f.past).limit(limit);
    return rows.map(EventSummary.fromJson).toList();
  }

  /// D-070 sessions inside festivals that their organizers list on their own.
  Future<List<SessionSummary>> sessions(EventFilters f, {int limit = 12}) async {
    if (f.past || f.type == 'festival') return const [];
    var query = _db
        .from('event_sessions')
        .select('''
          id, slug, name, kind, starts_at, ends_at, venue, poster_url,
          events!inner ( id, slug, name, poster_url, venue, status, visibility, format,
            organizations!inner ( slug, name, status, university_id ) )''')
        .eq('listed', true)
        .eq('events.status', 'published')
        .eq('events.visibility', 'public')
        .eq('events.organizations.status', 'approved')
        .isFilter('events.organizations.deleted_at', null)
        .gte('ends_at', DateTime.now().toUtc().toIso8601String());
    final kinds = switch (f.type) {
      'competition' => ['competition'],
      'workshop' => ['workshop'],
      'concert' => ['concert'],
      _ => null,
    };
    if (kinds != null) query = query.inFilter('kind', kinds);
    final q = cleanSearch(f.search);
    if (q.isNotEmpty) query = query.ilike('name', '%$q%');
    if (f.universityId != null) query = query.eq('events.organizations.university_id', f.universityId!);
    final rows = await query.order('starts_at', ascending: true).limit(limit);
    return rows.map(SessionSummary.fromJson).toList();
  }

  /// How many tickets are left per event (smallest set of calls: one per event).
  Future<Map<String, int>> remainingFor(List<String> eventIds) async {
    final result = <String, int>{};
    await Future.wait([
      for (final id in eventIds)
        _db
            .rpc<List<dynamic>>('event_availability', params: {'p_event_id': id})
            .then((rows) {
              result[id] = rows.cast<Map<String, dynamic>>().fold(
                0,
                (sum, a) => sum + ((a['remaining'] as num?)?.toInt() ?? 0),
              );
            })
            .catchError((_) {}),
    ]);
    return result;
  }

  Future<Announcement?> announcement() async {
    final row = await _db
        .from('site_settings')
        .select('announcement, announcement_tone, announcement_active')
        .eq('id', 1)
        .maybeSingle();
    final text = (row?['announcement'] as String?)?.trim();
    if (row == null || row['announcement_active'] != true || text == null || text.isEmpty) return null;
    return Announcement(text: text, warning: row['announcement_tone'] == 'warning');
  }

  Future<EventDetails?> details(String eventId) async {
    final row = await _db.from('events').select('$eventCardSelect, description').eq('id', eventId).maybeSingle();
    if (row == null) return null;

    final (types, availabilityRows) = await (
      _db
          .from('ticket_types')
          .select('id, name, description, price_paisa')
          .eq('event_id', eventId)
          .order('sort_order')
          .order('created_at'),
      _db.rpc<List<dynamic>>('event_availability', params: {'p_event_id': eventId}),
    ).wait;
    final availability = availabilityRows.cast<Map<String, dynamic>>();
    final remaining = {
      for (final a in availability) a['ticket_type_id'] as String: (a['remaining'] as num?)?.toInt() ?? 0,
    };

    return EventDetails(
      event: EventSummary.fromJson(row),
      description: row['description'] as String?,
      ticketTypes: [
        for (final t in types)
          TicketType(
            id: t['id'] as String,
            name: t['name'] as String,
            description: t['description'] as String?,
            pricePaisa: (t['price_paisa'] as num).toInt(),
            remaining: remaining[t['id']] ?? 0,
          ),
      ],
    );
  }
}

/// Remove characters that have meaning in PostgREST filters (same as the web).
String cleanSearch(String q) {
  final cleaned = q.replaceAll(RegExp(r"[^\p{L}\p{N}\s'-]", unicode: true), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return String.fromCharCodes(cleaned.runes.take(60));
}

final eventsRepositoryProvider = Provider((ref) => EventsRepository(ref.watch(supabaseClientProvider)));
