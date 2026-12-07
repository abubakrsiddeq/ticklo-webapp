/// One result line of a competition (FES-13): place, label and team name.
class SessionResult {
  const SessionResult({required this.place, required this.label, required this.name});
  final int place;
  final String label;
  final String name;
}

/// A session of a festival or competition (event_schedule RPC, D-044).
class FestivalSession {
  const FestivalSession({
    required this.id,
    required this.name,
    required this.kind,
    required this.description,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.capacity,
    required this.remaining,
    required this.passAccess,
    required this.teamMin,
    required this.teamMax,
    required this.feeMode,
    required this.feePaisa,
    required this.needsApproval,
    required this.registrationTypeId,
    required this.registrationEndsAt,
    required this.results,
    required this.posterUrl,
    required this.form,
    required this.attendeeNames,
    required this.attendeeUniversity,
    required this.questions,
    required this.memberRequired,
    this.slug,
  });

  /// Its page: `/e/<society>/<event>/s/<slug>`.
  final String? slug;

  final String id;
  final String name;
  final String kind;
  final String? description;
  final String? venue;
  final DateTime startsAt;
  final DateTime endsAt;
  final int? capacity;

  /// Seats (or competition places) left; null = no limit.
  final int? remaining;
  final bool passAccess;
  final int teamMin;
  final int teamMax;
  final String feeMode;
  final int? feePaisa;
  final bool needsApproval;

  /// The hidden ticket type that carries a competition's entry fee.
  final String? registrationTypeId;
  final DateTime? registrationEndsAt;
  final List<SessionResult> results;
  final String? posterUrl;

  /// {member: [...], team: [...]} form definitions (D-068 / D-069).
  final Map<String, dynamic> form;
  final String attendeeNames;
  final String attendeeUniversity;
  final List<dynamic> questions;
  final List<String> memberRequired;

  bool get isCompetition => kind == 'competition';
  bool get isTeam => teamMax > 1;
  bool get full => remaining != null && remaining! <= 0;
  bool isNow(DateTime now) => !now.isBefore(startsAt) && now.isBefore(endsAt);
  bool registrationOpen(DateTime now) => now.isBefore(registrationEndsAt ?? startsAt);

  bool overlaps(FestivalSession other) => startsAt.isBefore(other.endsAt) && other.startsAt.isBefore(endsAt);

  factory FestivalSession.fromRow(Map<String, dynamic> row) {
    DateTime? date(String key) => row[key] is String ? DateTime.parse(row[key] as String) : null;
    final results =
        (row['results'] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(
              (r) => SessionResult(
                place: (r['place'] as num?)?.toInt() ?? 0,
                label: r['label'] as String? ?? '',
                name: r['name'] as String? ?? '',
              ),
            )
            .toList()
          ..sort((a, b) => a.place.compareTo(b.place));
    final form = row['form'];
    return FestivalSession(
      slug: row['slug'] as String?,
      id: row['id'] as String,
      name: row['name'] as String,
      kind: row['kind'] as String? ?? 'other',
      description: row['description'] as String?,
      venue: row['venue'] as String?,
      startsAt: DateTime.parse(row['starts_at'] as String),
      endsAt: DateTime.parse(row['ends_at'] as String),
      capacity: (row['capacity'] as num?)?.toInt(),
      remaining: (row['remaining'] as num?)?.toInt(),
      passAccess: row['pass_access'] == true,
      teamMin: (row['team_min'] as num?)?.toInt() ?? 1,
      teamMax: (row['team_max'] as num?)?.toInt() ?? 1,
      feeMode: row['fee_mode'] as String? ?? 'per_team',
      feePaisa: (row['fee_paisa'] as num?)?.toInt(),
      needsApproval: row['needs_approval'] == true,
      registrationTypeId: row['registration_type_id'] as String?,
      registrationEndsAt: date('registration_ends_at'),
      results: results,
      posterUrl: row['poster_url'] as String?,
      form: form is Map<String, dynamic> ? form : const {},
      attendeeNames: row['attendee_names'] as String? ?? 'off',
      attendeeUniversity: row['attendee_university'] as String? ?? 'off',
      questions: row['questions'] as List? ?? const [],
      memberRequired: (row['member_required'] as List? ?? const []).cast<String>(),
    );
  }
}
