import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/features/events/data/events_repository.dart';
import 'package:ticklo/features/events/data/societies_repository.dart';
import 'package:ticklo/features/events/domain/announcement.dart';
import 'package:ticklo/features/events/domain/event_details.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';
import 'package:ticklo/features/events/domain/society_summary.dart';

/// What the student typed in the search box on the Events tab.
final eventSearchProvider = NotifierProvider<EventSearch, String>(EventSearch.new);

class EventSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

/// Upcoming public events (Explore home), filtered by the search box.
final upcomingEventsProvider = FutureProvider<List<EventSummary>>((ref) {
  final search = ref.watch(eventSearchProvider);
  return ref.watch(eventsRepositoryProvider).upcoming(search: search);
});

/// Sessions inside festivals listed on their own (Explore home).
final listedSessionsProvider = FutureProvider<List<SessionSummary>>((ref) {
  return ref.watch(eventsRepositoryProvider).sessions(const EventFilters());
});

/// Tickets left for the events in "This week".
final remainingProvider = FutureProvider.family<Map<String, int>, String>((ref, joinedIds) {
  final ids = joinedIds.isEmpty ? <String>[] : joinedIds.split(',');
  return ref.watch(eventsRepositoryProvider).remainingFor(ids);
});

final announcementProvider = FutureProvider<Announcement?>((ref) {
  return ref.watch(eventsRepositoryProvider).announcement();
});

/// Search results for a set of filters.
final searchResultsProvider = FutureProvider.autoDispose
    .family<({List<EventSummary> events, List<SessionSummary> sessions}), EventFilters>((ref, filters) async {
      final repo = ref.watch(eventsRepositoryProvider);
      final (events, sessions) = await (repo.list(filters), repo.sessions(filters, limit: 30)).wait;
      return (events: events, sessions: sessions);
    });

/// One event with its ticket types, for the event page.
final eventDetailsProvider = FutureProvider.family<EventDetails?, String>((ref, id) {
  return ref.watch(eventsRepositoryProvider).details(id);
});

final societySearchProvider = NotifierProvider<EventSearch, String>(EventSearch.new);

final societiesProvider = FutureProvider<List<SocietySummary>>((ref) {
  final search = ref.watch(societySearchProvider);
  return ref.watch(societiesRepositoryProvider).list(search: search);
});

final societyPageProvider = FutureProvider.autoDispose.family<SocietyPage?, String>((ref, idOrSlug) {
  return ref.watch(societiesRepositoryProvider).page(idOrSlug);
});
