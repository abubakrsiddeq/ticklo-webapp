enum TicketSale { on, notStarted, ended }

/// A ticket type on the event page: prices (early bird), sale window, seats
/// left and, for festivals, what it opens (D-044).
class EventTicketType {
  const EventTicketType({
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
    required this.allSessions,
    required this.sessionIds,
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

  /// Festival pass: opens every session included in passes.
  final bool allSessions;

  /// The sessions this ticket opens (when not a pass).
  final List<String> sessionIds;

  bool isEarlyBird(DateTime now) => earlyPricePaisa != null && earlyUntil != null && now.isBefore(earlyUntil!);
  int priceNow(DateTime now) => isEarlyBird(now) ? earlyPricePaisa! : pricePaisa;
  bool get soldOut => remaining <= 0;

  TicketSale sale(DateTime now, {required DateTime saleEndFallback}) {
    if (saleStartsAt != null && now.isBefore(saleStartsAt!)) return TicketSale.notStarted;
    return now.isBefore(saleEndsAt ?? saleEndFallback) ? TicketSale.on : TicketSale.ended;
  }

  factory EventTicketType.fromRow(
    Map<String, dynamic> row, {
    required int remaining,
    required List<String> sessionIds,
  }) {
    DateTime? date(String key) => row[key] is String ? DateTime.parse(row[key] as String) : null;
    return EventTicketType(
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
