import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/ticket_type.dart';

/// Everything the event page shows.
class EventDetails {
  EventDetails({required this.event, required this.description, required this.ticketTypes});

  final EventSummary event;
  final String? description;
  final List<TicketType> ticketTypes;
}
