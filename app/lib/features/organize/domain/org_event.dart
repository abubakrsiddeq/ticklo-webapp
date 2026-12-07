/// One of the society's events on the Organize screens (any status).
class OrgEvent {
  const OrgEvent({
    required this.id,
    required this.slug,
    required this.name,
    required this.status,
    required this.format,
    required this.startsAt,
    required this.endsAt,
    required this.visibility,
    required this.capacity,
    this.reviewNote,
    this.posterUrl,
    this.pending = 0,
    this.sold = 0,
    this.setup = const SetupCounts(),
    this.venue,
    this.cancelledAt,
    this.cancelReason,
    this.ticketForm,
  });

  final String id;
  final String slug;
  final String name;

  /// draft, pending_review, published, rejected or cancelled.
  final String status;

  /// single, festival or competition.
  final String format;
  final DateTime startsAt;
  final DateTime endsAt;
  final String visibility;
  final int capacity;
  final String? reviewNote;
  final String? posterUrl;

  /// Payments waiting for the society to check.
  final int pending;

  /// Valid and checked-in tickets.
  final int sold;
  final SetupCounts setup;

  /// Only on the event's own screens ([hubSelect]).
  final String? venue;
  final DateTime? cancelledAt;
  final String? cancelReason;

  /// The ticket form (a list of fields, D-069), for showing buyers' answers.
  final Object? ticketForm;

  bool get isDraft => status == 'draft' || status == 'rejected';
  bool get isLive => status == 'published';
  bool get isFestival => format == 'festival';
  bool get isCompetition => format == 'competition';

  static const select =
      'id, slug, name, status, format, starts_at, ends_at, visibility, capacity, review_note, poster_url';
  static const hubSelect = '$select, venue, cancelled_at, cancel_reason, ticket_form';

  factory OrgEvent.fromRow(Map<String, dynamic> r, {int pending = 0, int sold = 0, SetupCounts? setup}) => OrgEvent(
    id: r['id'] as String,
    slug: r['slug'] as String,
    name: r['name'] as String,
    status: r['status'] as String,
    format: (r['format'] as String?) ?? 'single',
    startsAt: DateTime.parse(r['starts_at'] as String),
    endsAt: DateTime.parse(r['ends_at'] as String),
    visibility: (r['visibility'] as String?) ?? 'public',
    capacity: (r['capacity'] as num?)?.toInt() ?? 0,
    reviewNote: r['review_note'] as String?,
    posterUrl: r['poster_url'] as String?,
    pending: pending,
    sold: sold,
    setup: setup ?? const SetupCounts(),
    venue: r['venue'] as String?,
    cancelledAt: r['cancelled_at'] is String ? DateTime.parse(r['cancelled_at'] as String) : null,
    cancelReason: r['cancel_reason'] as String?,
    ticketForm: r['ticket_form'],
  );
}

/// What a draft has so far (same rules as submit_event).
class SetupCounts {
  const SetupCounts({
    this.sessions = 0,
    this.competitions = 0,
    this.tickets = 0,
    this.paidTickets = 0,
    this.accounts = 0,
  });
  final int sessions;
  final int competitions;
  final int tickets;
  final int paidTickets;
  final int accounts;
}
