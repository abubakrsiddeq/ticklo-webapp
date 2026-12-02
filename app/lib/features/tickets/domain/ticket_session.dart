/// A festival session a ticket opens, and when it was entered (D-044).
class TicketSession {
  const TicketSession({
    required this.id,
    required this.name,
    required this.startsAt,
    required this.venue,
    this.enteredAt,
  });
  final String id;
  final String name;
  final DateTime startsAt;
  final String? venue;
  final DateTime? enteredAt;
}
