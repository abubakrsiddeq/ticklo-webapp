/// An event I promote (my_ambassador_events, AMB-13).
class AmbassadorEvent {
  const AmbassadorEvent({
    required this.eventId,
    required this.eventName,
    required this.eventSlug,
    required this.orgName,
    required this.orgSlug,
    required this.startsAt,
    required this.endsAt,
    required this.code,
    required this.creditedTickets,
    required this.pendingTickets,
    required this.rewardPaisa,
    required this.paidPaisa,
    required this.rank,
    required this.ambassadors,
  });

  final String eventId;
  final String eventName;
  final String eventSlug;
  final String orgName;
  final String orgSlug;
  final DateTime startsAt;
  final DateTime endsAt;
  final String code;
  final int creditedTickets;
  final int pendingTickets;
  final int rewardPaisa;
  final int paidPaisa;
  final int? rank;
  final int ambassadors;

  factory AmbassadorEvent.fromRow(Map<String, dynamic> r) => AmbassadorEvent(
    eventId: r['event_id'] as String,
    eventName: r['event_name'] as String,
    eventSlug: r['event_slug'] as String,
    orgName: r['org_name'] as String,
    orgSlug: r['org_slug'] as String,
    startsAt: DateTime.parse(r['starts_at'] as String),
    endsAt: DateTime.parse(r['ends_at'] as String),
    code: r['ref_code'] as String? ?? '',
    creditedTickets: (r['credited_tickets'] as num?)?.toInt() ?? 0,
    pendingTickets: (r['pending_tickets'] as num?)?.toInt() ?? 0,
    rewardPaisa: (r['reward_paisa'] as num?)?.toInt() ?? 0,
    paidPaisa: (r['paid_paisa'] as num?)?.toInt() ?? 0,
    rank: (r['rank'] as num?)?.toInt(),
    ambassadors: (r['ambassadors'] as num?)?.toInt() ?? 0,
  );
}
