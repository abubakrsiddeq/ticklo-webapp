import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/domain/ticket_event.dart';

/// All of the student's tickets for one event (one card on My tickets).
class TicketGroup {
  const TicketGroup({required this.event, required this.tickets});

  final TicketEvent event;
  final List<Ticket> tickets;
}

/// Groups tickets by event like the web's My tickets page: upcoming events
/// soonest first, past events most recent first. Tickets keep their booking
/// order inside a group (#1, #2…).
({List<TicketGroup> upcoming, List<TicketGroup> past}) groupTickets(List<Ticket> tickets, DateTime now) {
  final byEvent = <String, List<Ticket>>{};
  for (final t in [...tickets]..sort((a, b) => a.createdAt.compareTo(b.createdAt))) {
    byEvent.putIfAbsent(t.event.id, () => []).add(t);
  }
  final groups = [for (final list in byEvent.values) TicketGroup(event: list.first.event, tickets: list)];
  final upcoming = groups.where((g) => !g.event.hasEnded(now)).toList()
    ..sort((a, b) => a.event.startsAt.compareTo(b.event.startsAt));
  final past = groups.where((g) => g.event.hasEnded(now)).toList()
    ..sort((a, b) => b.event.startsAt.compareTo(a.event.startsAt));
  return (upcoming: upcoming, past: past);
}
