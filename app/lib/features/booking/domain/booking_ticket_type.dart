enum SaleState { on, notStarted, ended }

/// A ticket type that can be booked, with how many are left (`event_availability`).
class BookingTicketType {
  const BookingTicketType({
    required this.id,
    required this.name,
    required this.description,
    required this.pricePaisa,
    required this.earlyPricePaisa,
    required this.earlyUntil,
    required this.remaining,
    required this.requiresStudentCard,
    required this.saleStartsAt,
    required this.saleEndsAt,
    this.allSessions = true,
    this.sessionIds = const [],
  });

  final String id;
  final String name;
  final String? description;
  final int pricePaisa;
  final int? earlyPricePaisa;
  final DateTime? earlyUntil;
  final int remaining;
  final bool requiresStudentCard;
  final DateTime? saleStartsAt;
  final DateTime? saleEndsAt;

  /// Festival pass (opens every session in passes) or the sessions it opens.
  final bool allSessions;
  final List<String> sessionIds;

  bool isEarlyBird(DateTime now) => earlyPricePaisa != null && earlyUntil != null && now.isBefore(earlyUntil!);

  /// D-072: the price in force. Postgres charges the same.
  int priceNow(DateTime now) => isEarlyBird(now) ? earlyPricePaisa! : pricePaisa;

  /// Sale window (web: ticketSaleEnd for events without sessions: the ticket's own
  /// end, else the event start).
  SaleState saleState(DateTime now, {required DateTime eventStartsAt}) {
    if (saleStartsAt != null && now.isBefore(saleStartsAt!)) return SaleState.notStarted;
    final end = saleEndsAt ?? eventStartsAt;
    return now.isBefore(end) ? SaleState.on : SaleState.ended;
  }

  bool canBuy(DateTime now, {required DateTime eventStartsAt}) =>
      remaining > 0 && saleState(now, eventStartsAt: eventStartsAt) == SaleState.on;

  factory BookingTicketType.fromRow(
    Map<String, dynamic> row, {
    required int remaining,
    List<String> sessionIds = const [],
  }) {
    DateTime? date(String key) => row[key] is String ? DateTime.parse(row[key] as String) : null;
    return BookingTicketType(
      id: row['id'] as String,
      name: row['name'] as String,
      description: row['description'] as String?,
      pricePaisa: (row['price_paisa'] as num).toInt(),
      earlyPricePaisa: (row['early_price_paisa'] as num?)?.toInt(),
      earlyUntil: date('early_until'),
      remaining: remaining,
      requiresStudentCard: row['requires_student_card'] == true,
      saleStartsAt: date('sale_starts_at'),
      saleEndsAt: date('sale_ends_at'),
      allSessions: row['all_sessions'] != false,
      sessionIds: sessionIds,
    );
  }
}
