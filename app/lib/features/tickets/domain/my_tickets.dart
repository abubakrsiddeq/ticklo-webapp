import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';

/// Everything on the My tickets tab, plus where it came from. This whole
/// object is what gets saved on the phone for offline use.
class MyTickets {
  const MyTickets({
    required this.tickets,
    required this.pendingOrders,
    required this.updatedAt,
    this.isOffline = false,
  });

  final List<Ticket> tickets;
  final List<PendingOrder> pendingOrders;

  /// When this data last came from the server.
  final DateTime updatedAt;

  /// True when the last refresh failed and this is the saved copy.
  final bool isOffline;

  static final empty = MyTickets(tickets: const [], pendingOrders: const [], updatedAt: DateTime.utc(2000));

  Ticket? byId(String id) {
    for (final t in tickets) {
      if (t.id == id) return t;
    }
    return null;
  }

  MyTickets copyWith({List<Ticket>? tickets, bool? isOffline}) => MyTickets(
    tickets: tickets ?? this.tickets,
    pendingOrders: pendingOrders,
    updatedAt: updatedAt,
    isOffline: isOffline ?? this.isOffline,
  );

  /// Saved copy format. Bump [version] when the shape changes; an old copy
  /// is then ignored and fetched again.
  static const version = 1;

  Map<String, dynamic> toJson() => {
    'v': version,
    'updated_at': updatedAt.toUtc().toIso8601String(),
    'tickets': [for (final t in tickets) t.toJson()],
    'pending_orders': [for (final o in pendingOrders) o.toJson()],
  };

  /// Returns null for an unknown or broken saved copy.
  static MyTickets? fromJson(Map<String, dynamic> json) {
    if (json['v'] != version) return null;
    return MyTickets(
      tickets: [for (final t in json['tickets'] as List<dynamic>) Ticket.fromJson(t as Map<String, dynamic>)],
      pendingOrders: [
        for (final o in json['pending_orders'] as List<dynamic>) PendingOrder.fromJson(o as Map<String, dynamic>),
      ],
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
