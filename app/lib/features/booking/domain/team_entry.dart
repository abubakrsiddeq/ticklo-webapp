/// One of my competition registrations (my_team_registrations RPC, FES-10/11).
class TeamEntry {
  const TeamEntry({
    required this.id,
    required this.teamName,
    required this.memberCount,
    required this.status,
    required this.rejectReason,
    required this.sessionId,
    required this.sessionName,
    required this.sessionStartsAt,
    required this.needsApproval,
    required this.eventId,
    required this.eventName,
    required this.orderId,
    required this.orderStatus,
    required this.holdExpiresAt,
    required this.feePaisa,
    required this.feeMode,
    required this.payBy,
  });

  final String id;
  final String teamName;
  final int memberCount;

  /// pending (applied), approved, rejected or withdrawn.
  final String status;
  final String? rejectReason;
  final String sessionId;
  final String sessionName;
  final DateTime sessionStartsAt;
  final bool needsApproval;
  final String eventId;
  final String eventName;
  final String? orderId;
  final String? orderStatus;
  final DateTime? holdExpiresAt;
  final int feePaisa;
  final String feeMode;

  /// D-064: an accepted team keeps its place until then (48 hours).
  final DateTime? payBy;

  int get totalFee => feeMode == 'per_member' ? feePaisa * memberCount : feePaisa;

  /// What the card says: Applied, Accepted (pay), Paid, In review, Declined, Withdrawn.
  String stage(DateTime now) {
    if (status == 'withdrawn') return 'withdrawn';
    if (status == 'rejected') return 'declined';
    if (orderStatus == 'approved') return 'paid';
    if (orderStatus == 'under_review') return 'in_review';
    if (orderStatus == 'awaiting_payment' && holdExpiresAt != null && holdExpiresAt!.isAfter(now)) return 'paying';
    if (status == 'approved' && totalFee > 0) return 'pay_now';
    if (status == 'approved') return 'paid';
    return 'applied';
  }

  bool canChange(DateTime now) => status != 'withdrawn' && status != 'rejected' && sessionStartsAt.isAfter(now);
  bool canWithdraw(DateTime now) => canChange(now) && orderStatus != 'approved' && orderStatus != 'under_review';

  factory TeamEntry.fromRow(Map<String, dynamic> row) {
    DateTime? date(String k) => row[k] is String ? DateTime.parse(row[k] as String) : null;
    return TeamEntry(
      id: row['id'] as String,
      teamName: row['team_name'] as String? ?? '',
      memberCount: (row['member_count'] as num?)?.toInt() ?? 1,
      status: row['status'] as String,
      rejectReason: row['reject_reason'] as String?,
      sessionId: row['session_id'] as String,
      sessionName: row['session_name'] as String? ?? '',
      sessionStartsAt: DateTime.parse(row['session_starts_at'] as String),
      needsApproval: row['needs_approval'] == true,
      eventId: row['event_id'] as String,
      eventName: row['event_name'] as String? ?? '',
      orderId: row['order_id'] as String?,
      orderStatus: row['order_status'] as String?,
      holdExpiresAt: date('hold_expires_at'),
      feePaisa: (row['fee_paisa'] as num?)?.toInt() ?? 0,
      feeMode: row['fee_mode'] as String? ?? 'per_team',
      payBy: date('pay_by'),
    );
  }
}
