/// Live numbers of an event (event_stats RPC, same as the website's LiveStats).
class EventStats {
  const EventStats({
    this.capacity = 0,
    this.checkedIn = 0,
    this.totalTickets = 0,
    this.pendingReview = 0,
    this.awaitingPayment = 0,
    this.approvedOrders = 0,
    this.collectedPaisa = 0,
    this.printedTickets = 0,
    this.onlineTickets,
    this.printedSold = 0,
    this.printedComp = 0,
    this.printedRevenuePaisa = 0,
    this.printedCashPaisa = 0,
    this.byType = const [],
  });

  final int capacity;
  final int checkedIn;
  final int totalTickets;
  final int pendingReview;
  final int awaitingPayment;
  final int approvedOrders;
  final int collectedPaisa;
  final int printedTickets;
  final int? onlineTickets;
  final int printedSold;
  final int printedComp;
  final int printedRevenuePaisa;
  final int printedCashPaisa;
  final List<TypeStats> byType;

  /// Tickets that count as sold: online plus paper sold (or all tickets on older servers).
  int get sold => onlineTickets != null ? onlineTickets! + printedSold : totalTickets;
  int get moneyPaisa => collectedPaisa + printedCashPaisa;

  static int _i(Object? v) => (v as num?)?.toInt() ?? 0;

  factory EventStats.fromJson(Object? j) {
    if (j is! Map) return const EventStats();
    final types = j['by_type'];
    return EventStats(
      capacity: _i(j['capacity']),
      checkedIn: _i(j['checked_in']),
      totalTickets: _i(j['total_tickets']),
      pendingReview: _i(j['pending_review']),
      awaitingPayment: _i(j['awaiting_payment']),
      approvedOrders: _i(j['approved_orders']),
      collectedPaisa: _i(j['collected_paisa']),
      printedTickets: _i(j['printed_tickets']),
      onlineTickets: (j['online_tickets'] as num?)?.toInt(),
      printedSold: _i(j['printed_sold']),
      printedComp: _i(j['printed_comp']),
      printedRevenuePaisa: _i(j['printed_revenue_paisa']),
      printedCashPaisa: _i(j['printed_cash_paisa']),
      byType: types is List ? [for (final t in types) TypeStats.fromJson(t as Map<Object?, Object?>)] : const [],
    );
  }
}

class TypeStats {
  const TypeStats({
    required this.id,
    required this.name,
    required this.pricePaisa,
    required this.quantity,
    required this.sold,
    required this.held,
    required this.printed,
    required this.printedSold,
    required this.checkedIn,
  });
  final String id;
  final String name;
  final int pricePaisa;
  final int quantity;
  final int sold;
  final int held;
  final int printed;
  final int printedSold;
  final int checkedIn;

  factory TypeStats.fromJson(Map<Object?, Object?> j) => TypeStats(
    id: j['ticket_type_id'] as String? ?? '',
    name: j['name'] as String? ?? 'Ticket',
    pricePaisa: EventStats._i(j['price_paisa']),
    quantity: EventStats._i(j['quantity']),
    sold: EventStats._i(j['sold']),
    held: EventStats._i(j['held']),
    printed: EventStats._i(j['printed']),
    printedSold: EventStats._i(j['printed_sold']),
    checkedIn: EventStats._i(j['checked_in']),
  );
}

/// One festival session's numbers (session_stats RPC).
class SessionStats {
  const SessionStats({
    required this.id,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.capacity,
    required this.taken,
    required this.tickets,
    required this.checkedIn,
    required this.teamsPending,
    required this.teamsPaid,
  });
  final String id;
  final String name;
  final String kind;
  final DateTime startsAt;
  final int capacity;
  final int taken;
  final int tickets;
  final int checkedIn;
  final int teamsPending;
  final int teamsPaid;

  factory SessionStats.fromJson(Map<Object?, Object?> j) => SessionStats(
    id: j['session_id'] as String,
    name: j['name'] as String? ?? 'Session',
    kind: j['kind'] as String? ?? 'other',
    startsAt: DateTime.parse(j['starts_at'] as String),
    capacity: EventStats._i(j['capacity']),
    taken: EventStats._i(j['taken']),
    tickets: EventStats._i(j['tickets']),
    checkedIn: EventStats._i(j['checked_in']),
    teamsPending: EventStats._i(j['teams_pending']),
    teamsPaid: EventStats._i(j['teams_paid']),
  );
}

/// FES-15 (D-045): a step to get a draft live.
class SetupStep {
  const SetupStep({
    required this.key,
    required this.label,
    required this.detail,
    required this.done,
    required this.page,
    this.optional = false,
  });
  final String key;
  final String label;
  final String detail;
  final bool done;
  final bool optional;

  /// The event page that fixes it: details, tickets, schedule.
  final String page;
}
