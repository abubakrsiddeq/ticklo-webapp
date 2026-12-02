/// A place in a waitlist (D-071, my_waitlist RPC).
class WaitlistEntry {
  const WaitlistEntry({
    required this.id,
    required this.status,
    required this.position,
    required this.offerExpiresAt,
    required this.ticketTypeId,
    required this.sessionId,
    required this.targetName,
    required this.eventName,
    this.eventSlug,
    this.orgSlug,
  });

  final String id;

  /// waiting or offered (a ticket is held for 2 hours).
  final String status;
  final int position;
  final DateTime? offerExpiresAt;
  final String? ticketTypeId;
  final String? sessionId;
  final String targetName;
  final String eventName;
  final String? eventSlug;
  final String? orgSlug;

  bool get isOffered => status == 'offered' && offerExpiresAt != null && offerExpiresAt!.isAfter(DateTime.now());

  factory WaitlistEntry.fromRow(Map<String, dynamic> row) => WaitlistEntry(
    id: row['id'] as String,
    status: row['status'] as String,
    position: (row['line_position'] as num?)?.toInt() ?? 0,
    offerExpiresAt: row['offer_expires_at'] is String ? DateTime.parse(row['offer_expires_at'] as String) : null,
    ticketTypeId: row['ticket_type_id'] as String?,
    sessionId: row['session_id'] as String?,
    targetName: row['target_name'] as String? ?? '',
    eventName: row['event_name'] as String? ?? '',
    eventSlug: row['event_slug'] as String?,
    orgSlug: row['org_slug'] as String?,
  );
}
