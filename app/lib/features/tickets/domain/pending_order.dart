/// A booking that has no tickets yet (Bookings in progress on the web):
/// waiting for payment, being checked by the society, or rejected.
class PendingOrder {
  const PendingOrder({
    required this.id,
    required this.refCode,
    required this.status,
    required this.totalPaisa,
    required this.holdExpiresAt,
    required this.eventName,
    required this.eventEndsAt,
  });

  final String id;

  /// e.g. "TL-048213", what the student writes in the transfer remarks.
  final String refCode;
  final String status;
  final int totalPaisa;
  final DateTime? holdExpiresAt;
  final String eventName;
  final DateTime eventEndsAt;

  /// Same as effectiveStatus in web/lib/queries/orders.ts: an unpaid hold
  /// that ran out is "expired" even before the cron job marks it.
  String effectiveStatus(DateTime now) {
    if (status == 'awaiting_payment' && holdExpiresAt != null && !holdExpiresAt!.isAfter(now)) {
      return 'expired';
    }
    return status;
  }

  /// Shown under Bookings in progress (like the web): event not over, not expired.
  bool isActive(DateTime now) => eventEndsAt.isAfter(now) && effectiveStatus(now) != 'expired';

  /// Website page to continue: pay, or see the review status.
  String webPath(DateTime now) => effectiveStatus(now) == 'awaiting_payment' ? '/checkout/$id' : '/checkout/$id/status';

  factory PendingOrder.fromRow(Map<String, dynamic> row) {
    final event = row['events'] as Map<String, dynamic>;
    final hold = row['hold_expires_at'];
    return PendingOrder(
      id: row['id'] as String,
      refCode: row['ref_code'] as String,
      status: row['status'] as String,
      totalPaisa: (row['total_paisa'] as num).toInt(),
      holdExpiresAt: hold is String ? DateTime.parse(hold) : null,
      eventName: event['name'] as String,
      eventEndsAt: DateTime.parse(event['ends_at'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'ref_code': refCode,
    'status': status,
    'total_paisa': totalPaisa,
    'hold_expires_at': holdExpiresAt?.toUtc().toIso8601String(),
    'events': {'name': eventName, 'ends_at': eventEndsAt.toUtc().toIso8601String()},
  };

  factory PendingOrder.fromJson(Map<String, dynamic> json) => PendingOrder.fromRow(json);
}
