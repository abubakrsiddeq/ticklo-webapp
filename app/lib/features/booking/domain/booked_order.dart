/// The order create_order made (or the open one it found).
class BookedOrder {
  const BookedOrder({required this.orderId, required this.status, required this.existing});

  final String orderId;

  /// awaiting_payment, or approved for free tickets.
  final String status;

  /// A booking for this event was already in progress, so no new one was made.
  final bool existing;

  bool get isConfirmed => status == 'approved';

  factory BookedOrder.fromJson(Map<String, dynamic> json) => BookedOrder(
    orderId: json['order_id'] as String,
    status: json['status'] as String? ?? 'awaiting_payment',
    existing: json['existing'] == true,
  );
}
