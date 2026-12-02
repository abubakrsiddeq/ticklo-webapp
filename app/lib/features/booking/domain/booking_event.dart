import 'package:ticklo/features/booking/domain/booking_session.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';

/// Why this event is booked on the website instead of in the app (D-105).
/// Festivals are booked in the app since D-111.
enum WebOnlyReason {
  /// The ticket form asks for a file upload.
  fileUpload,
}

/// Everything the app's booking screen needs for one event.
class BookingEvent {
  const BookingEvent({
    required this.id,
    required this.name,
    required this.webPath,
    required this.societyName,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.maxPerOrder,
    required this.paused,
    required this.hasSessions,
    required this.fields,
    required this.ticketTypes,
    this.sessions = const [],
  });

  final String id;
  final String name;

  /// `/e/<society>/<event>` on the website.
  final String webPath;
  final String societyName;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final int maxPerOrder;

  /// D-084: TickLO paused sales, or the society is suspended / deleted.
  final bool paused;
  final bool hasSessions;

  /// The event's ticket form (D-069).
  final List<FormFieldDef> fields;
  final List<BookingTicketType> ticketTypes;

  /// Festival sessions (empty for a single event).
  final List<BookingSession> sessions;

  /// The sessions a ticket type opens (competitions never: they take team registrations).
  List<BookingSession> sessionsOf(BookingTicketType t) => [
    for (final s in sessions)
      if (!s.isCompetition && (t.allSessions ? s.passAccess : t.sessionIds.contains(s.id))) s,
  ];

  WebOnlyReason? get webOnlyReason {
    bool file(List<FormFieldDef> list) => list.any((f) => f.type == 'file' && !f.hidden);
    if (file(fields) || sessions.any((s) => !s.isCompetition && file(s.fields))) return WebOnlyReason.fileUpload;
    return null;
  }

  bool get isCancelled => status == 'cancelled';

  /// When online booking of a ticket closes without its own end: the event start,
  /// or for festivals the start of the last session it opens (web: ticketSaleEnd).
  DateTime saleEndFor(BookingTicketType t) {
    final starts = sessionsOf(t).map((s) => s.startsAt).toList()..sort();
    return starts.isEmpty ? startsAt : starts.last;
  }

  bool canBuy(BookingTicketType t, DateTime now) => t.canBuy(now, eventStartsAt: saleEndFor(t));
  SaleState saleState(BookingTicketType t, DateTime now) => t.saleState(now, eventStartsAt: saleEndFor(t));

  bool onSale(DateTime now) =>
      status == 'published' && !paused && endsAt.isAfter(now) && ticketTypes.any((t) => canBuy(t, now));

  /// Same wording as the website's closedReason.
  String closedReason(DateTime now) {
    if (isCancelled) return 'This event was cancelled. Ticket sales are closed.';
    if (!endsAt.isAfter(now)) return 'This event has ended.';
    if (paused) return 'Ticket sales are paused for now. Tickets already bought still work.';
    if (status != 'published') return 'Tickets go on sale after TickLO approves this event.';
    if (ticketTypes.every((t) => t.remaining <= 0)) return 'Sold out.';
    if (sessions.isEmpty && !startsAt.isAfter(now)) return 'Online booking closed when the event started.';
    if (ticketTypes.any((t) => saleState(t, now) == SaleState.notStarted)) {
      return 'Ticket sale has not started yet.';
    }
    return 'Ticket sale is closed.';
  }
}
