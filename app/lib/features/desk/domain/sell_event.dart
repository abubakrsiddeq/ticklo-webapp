/// An event where I may sell paper tickets or promote (my_sell_events, D-041/D-043).
class SellEvent {
  const SellEvent({
    required this.eventId,
    required this.eventName,
    required this.orgName,
    required this.startsAt,
    required this.access,
    required this.hasPrinted,
    required this.refCode,
  });

  final String eventId;
  final String eventName;
  final String orgName;
  final DateTime startsAt;

  /// organizer or seller.
  final String access;
  final bool hasPrinted;

  /// My ambassador code at this event, if I am one.
  final String? refCode;

  bool get isOrganizer => access == 'organizer';

  factory SellEvent.fromRow(Map<String, dynamic> r) => SellEvent(
    eventId: r['event_id'] as String,
    eventName: r['event_name'] as String,
    orgName: r['org_name'] as String? ?? '',
    startsAt: DateTime.parse(r['starts_at'] as String),
    access: r['access'] as String? ?? 'seller',
    hasPrinted: r['has_printed'] == true,
    refCode: r['ref_code'] as String?,
  );
}
