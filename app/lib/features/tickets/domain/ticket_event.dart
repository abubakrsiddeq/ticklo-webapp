/// The event a ticket is for, as much as the ticket screens need (also
/// saved on the phone for offline use).
class TicketEvent {
  const TicketEvent({
    required this.id,
    required this.name,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.status,
    required this.posterUrl,
    required this.societyName,
    required this.hasSessions,
  });

  final String id;
  final String name;
  final String? venue;
  final DateTime startsAt;
  final DateTime endsAt;
  final String status;
  final String? posterUrl;
  final String societyName;

  /// D-044: a festival with sessions. Its tickets are scanned once per session,
  /// so the QR stays after the first scan.
  final bool hasSessions;

  bool get isCancelled => status == 'cancelled';
  bool hasEnded(DateTime now) => !endsAt.isAfter(now);

  /// From a Supabase row: `events ( id, name, venue, starts_at, ends_at, status,
  /// poster_url, organizations ( name ) )`.
  factory TicketEvent.fromRow(Map<String, dynamic> row, {required bool hasSessions}) => TicketEvent(
    id: row['id'] as String,
    name: row['name'] as String,
    venue: row['venue'] as String?,
    startsAt: DateTime.parse(row['starts_at'] as String),
    endsAt: DateTime.parse(row['ends_at'] as String),
    status: row['status'] as String,
    posterUrl: row['poster_url'] as String?,
    societyName: (row['organizations'] as Map<String, dynamic>)['name'] as String,
    hasSessions: hasSessions,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'venue': venue,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'ends_at': endsAt.toUtc().toIso8601String(),
    'status': status,
    'poster_url': posterUrl,
    'society_name': societyName,
    'has_sessions': hasSessions,
  };

  factory TicketEvent.fromJson(Map<String, dynamic> json) => TicketEvent(
    id: json['id'] as String,
    name: json['name'] as String,
    venue: json['venue'] as String?,
    startsAt: DateTime.parse(json['starts_at'] as String),
    endsAt: DateTime.parse(json['ends_at'] as String),
    status: json['status'] as String,
    posterUrl: json['poster_url'] as String?,
    societyName: json['society_name'] as String,
    hasSessions: json['has_sessions'] as bool? ?? false,
  );
}
