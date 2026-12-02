import 'package:ticklo/features/events/domain/ambassador_info.dart';
import 'package:ticklo/features/events/domain/event_summary.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';

/// Everything the event page shows (EVT-03): the event, its tickets, a
/// festival's schedule, the ambassador program and my waitlist places.
class EventPage {
  const EventPage({
    required this.event,
    required this.description,
    required this.maxPerOrder,
    required this.paused,
    required this.ticketTypes,
    required this.sessions,
    required this.ambassador,
    required this.waitlist,
  });

  final EventSummary event;
  final String? description;
  final int maxPerOrder;

  /// D-084: TickLO paused sales, or the society is suspended.
  final bool paused;

  /// Bookable ticket types (competition entry fees are paid by registering).
  final List<EventTicketType> ticketTypes;
  final List<FestivalSession> sessions;
  final AmbassadorInfo? ambassador;
  final List<WaitlistEntry> waitlist;

  bool get hasSessions => sessions.isNotEmpty;
  List<FestivalSession> get competitions => sessions.where((s) => s.isCompetition).toList();

  /// When online booking of a ticket closes: its session start for festivals,
  /// else the event start (web: ticketSaleEnd).
  DateTime saleEndFallback(EventTicketType t) {
    if (!hasSessions) return event.startsAt;
    final opened = t.allSessions
        ? sessions.where((s) => s.passAccess)
        : sessions.where((s) => t.sessionIds.contains(s.id));
    final ends = opened.map((s) => s.startsAt).toList()..sort();
    return ends.isEmpty ? event.startsAt : ends.last;
  }

  TicketSale saleOf(EventTicketType t, DateTime now) => t.sale(now, saleEndFallback: saleEndFallback(t));

  bool canBuy(EventTicketType t, DateTime now) => !t.soldOut && saleOf(t, now) == TicketSale.on;

  bool onSale(DateTime now) =>
      event.status == 'published' && !paused && event.endsAt.isAfter(now) && ticketTypes.any((t) => canBuy(t, now));

  /// Lowest price you can book right now (early bird included).
  int? fromPrice(DateTime now) {
    final prices = ticketTypes.where((t) => canBuy(t, now)).map((t) => t.priceNow(now)).toList()..sort();
    return prices.firstOrNull;
  }

  WaitlistEntry? waitlistFor({String? ticketTypeId, String? sessionId}) {
    for (final w in waitlist) {
      if ((ticketTypeId != null && w.ticketTypeId == ticketTypeId) || (sessionId != null && w.sessionId == sessionId)) {
        return w;
      }
    }
    return null;
  }

  /// Sessions a ticket opens, in time order.
  List<FestivalSession> opensOf(EventTicketType t) {
    final list = t.allSessions
        ? sessions.where((s) => s.passAccess && !s.isCompetition)
        : sessions.where((s) => t.sessionIds.contains(s.id));
    return list.toList()..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }
}
