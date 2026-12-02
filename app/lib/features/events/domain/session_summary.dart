/// A session inside a festival that its organizer lists on its own
/// (D-070 "Inside festivals"), as the Explore cards show it.
class SessionSummary {
  SessionSummary({
    required this.id,
    required this.slug,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.venue,
    required this.posterUrl,
    required this.eventId,
    required this.eventName,
    required this.societyName,
  });

  final String id;
  final String slug;
  final String name;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? venue;
  final String? posterUrl;
  final String eventId;
  final String eventName;
  final String societyName;

  factory SessionSummary.fromJson(Map<String, dynamic> json) {
    final event = json['events'] as Map<String, dynamic>;
    final org = event['organizations'] as Map<String, dynamic>;
    return SessionSummary(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String,
      kind: json['kind'] as String? ?? 'other',
      startsAt: DateTime.parse(json['starts_at'] as String),
      endsAt: DateTime.parse(json['ends_at'] as String),
      venue: json['venue'] as String? ?? event['venue'] as String?,
      posterUrl: json['poster_url'] as String? ?? event['poster_url'] as String?,
      eventId: event['id'] as String,
      eventName: event['name'] as String,
      societyName: org['name'] as String,
    );
  }
}

/// Session kinds (same as web/lib/sessions.ts SESSION_KINDS).
const sessionKinds = <String, (String, String)>{
  'workshop': ('Workshop', '🛠️'),
  'competition': ('Competition', '🏆'),
  'concert': ('Concert / night', '🎤'),
  'talk': ('Talk / panel', '🎙️'),
  'other': ('Other', '📌'),
};

String kindLabel(String kind) => sessionKinds[kind]?.$1 ?? 'Session';
String kindEmoji(String kind) => sessionKinds[kind]?.$2 ?? '📌';
