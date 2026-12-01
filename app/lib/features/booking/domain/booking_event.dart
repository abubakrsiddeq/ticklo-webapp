import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';

/// Why this event is booked on the website instead of in the app (D-105).
enum WebOnlyReason {
  /// Festival with sessions: session tickets, session forms and clashes (D-044).
  festival,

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

  WebOnlyReason? get webOnlyReason {
    if (hasSessions) return WebOnlyReason.festival;
    if (fields.any((f) => f.type == 'file' && !f.hidden)) return WebOnlyReason.fileUpload;
    return null;
  }

  bool get isCancelled => status == 'cancelled';

  bool onSale(DateTime now) =>
      status == 'published' &&
      !paused &&
      endsAt.isAfter(now) &&
      ticketTypes.any((t) => t.canBuy(now, eventStartsAt: startsAt));

  /// Same wording as the website's closedReason.
  String closedReason(DateTime now) {
    if (isCancelled) return 'This event was cancelled. Ticket sales are closed.';
    if (!endsAt.isAfter(now)) return 'This event has ended.';
    if (paused) return 'Ticket sales are paused for now. Tickets already bought still work.';
    if (status != 'published') return 'Tickets go on sale after TickLO approves this event.';
    if (ticketTypes.every((t) => t.remaining <= 0)) return 'Sold out.';
    if (!startsAt.isAfter(now)) return 'Online booking closed when the event started.';
    if (ticketTypes.any((t) => t.saleState(now, eventStartsAt: startsAt) == SaleState.notStarted)) {
      return 'Ticket sale has not started yet.';
    }
    return 'Ticket sale is closed.';
  }
}
