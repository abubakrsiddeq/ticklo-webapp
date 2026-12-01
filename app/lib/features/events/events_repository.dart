import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'event.dart';

const _eventCardSelect = '''
  id, slug, name, poster_url, venue, starts_at, ends_at, status, visibility, format,
  organizations!inner ( id, slug, name, logo_url, university_id, universities ( id, name, short_name, city ) ),
  ticket_types ( price_paisa )
''';

/// Reads public events straight from Supabase. Row Level Security already
/// hides drafts, private events and unapproved societies; the filters below
/// match listPublicEvents in web/lib/queries/public.ts.
class EventsRepository {
  EventsRepository(this._db);

  final SupabaseClient _db;

  Future<List<EventSummary>> upcoming({String search = ''}) async {
    var query = _db
        .from('events')
        .select(_eventCardSelect)
        .inFilter('status', ['published', 'cancelled'])
        .eq('visibility', 'public')
        .eq('organizations.status', 'approved')
        .isFilter('organizations.deleted_at', null)
        .gte('ends_at', DateTime.now().toUtc().toIso8601String());

    final q = cleanSearch(search);
    if (q.isNotEmpty) query = query.ilike('name', '%$q%');

    final rows = await query.order('starts_at', ascending: true).limit(50);
    return rows.map(EventSummary.fromJson).toList();
  }

  Future<EventDetails?> details(String eventId) async {
    final row = await _db
        .from('events')
        .select('$_eventCardSelect, description')
        .eq('id', eventId)
        .maybeSingle();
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
  final cleaned = q
      .replaceAll(RegExp(r"[^\p{L}\p{N}\s'-]", unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  return String.fromCharCodes(cleaned.runes.take(60));
}

final eventsRepositoryProvider = Provider((ref) => EventsRepository(Supabase.instance.client));

final eventSearchProvider = NotifierProvider<EventSearch, String>(EventSearch.new);

class EventSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final upcomingEventsProvider = FutureProvider<List<EventSummary>>((ref) {
  final search = ref.watch(eventSearchProvider);
  return ref.watch(eventsRepositoryProvider).upcoming(search: search);
});

final eventDetailsProvider = FutureProvider.family<EventDetails?, String>((ref, id) {
  return ref.watch(eventsRepositoryProvider).details(id);
});
