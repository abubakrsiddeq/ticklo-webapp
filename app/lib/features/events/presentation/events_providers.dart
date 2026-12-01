import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/features/events/data/events_repository.dart';
import 'package:ticklo/features/events/domain/event_details.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';

/// What the student typed in the search box on the Events tab.
final eventSearchProvider = NotifierProvider<EventSearch, String>(EventSearch.new);

class EventSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

/// Upcoming public events, filtered by the search box.
final upcomingEventsProvider = FutureProvider<List<EventSummary>>((ref) {
  final search = ref.watch(eventSearchProvider);
  return ref.watch(eventsRepositoryProvider).upcoming(search: search);
});

/// One event with its ticket types, for the event page.
final eventDetailsProvider = FutureProvider.family<EventDetails?, String>((ref, id) {
  return ref.watch(eventsRepositoryProvider).details(id);
});
