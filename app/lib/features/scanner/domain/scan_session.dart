/// A festival session (workshop, concert, competition…) with its own door (D-044).
class ScanSession {
  const ScanSession({
    required this.id,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.venue,
  });

  final String id;
  final String name;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? venue;

  bool hasEnded(DateTime now) => endsAt.isBefore(now);
  bool isHappening(DateTime now) => !hasEnded(now) && !startsAt.isAfter(now);

  factory ScanSession.fromJson(Map<String, dynamic> json) => ScanSession(
    id: json['id'] as String,
    name: json['name'] as String,
    kind: json['kind'] as String? ?? 'other',
    startsAt: DateTime.parse(json['starts_at'] as String),
    endsAt: DateTime.parse(json['ends_at'] as String),
    venue: json['venue'] as String?,
  );
}
