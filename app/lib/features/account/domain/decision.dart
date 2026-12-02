/// One approve / reject about me (D-078, my_decision_history RPC).
class Decision {
  const Decision({
    required this.id,
    required this.action,
    required this.createdAt,
    required this.decidedBy,
    required this.byTicklo,
    required this.subject,
    required this.extra,
    required this.reason,
    required this.amountPaisa,
    required this.orderId,
    required this.eventName,
  });

  final int id;
  final String action;
  final DateTime createdAt;
  final String? decidedBy;
  final bool byTicklo;
  final String? subject;
  final String? extra;
  final String? reason;
  final int? amountPaisa;
  final String? orderId;
  final String? eventName;

  /// Same words as STUDENT_LABELS in web/lib/decisions.ts.
  String get label => switch (action) {
    'order.approve' => 'Payment approved',
    'order.reject' => 'Payment not approved',
    'order.cancel_by_buyer' => 'Booking cancelled',
    'dispute.resolve' => 'Report answered',
    'team.approve' => 'Team accepted',
    'team.reject' => 'Team not accepted',
    'ambassador.approve' => 'Application accepted',
    'ambassador.reject' => 'Application not accepted',
    _ => action,
  };

  bool get approved => action.endsWith('.approve');
  bool get rejected => action.endsWith('.reject');

  /// payments, teams or ambassador (the filter chips on My history).
  String get group => action.startsWith('team.')
      ? 'teams'
      : action.startsWith('ambassador.')
      ? 'ambassador'
      : 'payments';

  String get reasonLabel => action == 'dispute.resolve' ? "TickLO's note" : 'Reason';

  String get who => byTicklo ? 'the TickLO team' : (decidedBy ?? 'the society');

  factory Decision.fromRow(Map<String, dynamic> row) => Decision(
    id: (row['id'] as num).toInt(),
    action: row['action'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
    decidedBy: row['decided_by'] as String?,
    byTicklo: row['by_ticklo'] == true,
    subject: row['subject'] as String?,
    extra: row['extra'] as String?,
    reason: row['reason'] as String?,
    amountPaisa: (row['amount_paisa'] as num?)?.toInt(),
    orderId: row['order_id'] as String?,
    eventName: row['event_name'] as String?,
  );
}
