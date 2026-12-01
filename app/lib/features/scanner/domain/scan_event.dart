/// An event this person may scan at today (from the `my_scan_events` RPC:
/// published, not more than 6 hours after its end, and the person is an
/// organizer, a gate volunteer or a session scanner).
class ScanEvent {
  const ScanEvent({
    required this.id,
    required this.name,
    required this.orgName,
    required this.venue,
    required this.startsAt,
    required this.endsAt,
    required this.isOrganizer,
    required this.sessionsOnly,
  });

  final String id;
  final String name;
  final String orgName;
  final String? venue;
  final DateTime startsAt;
  final DateTime endsAt;

  /// Owner / member of the society (or admin): may undo any check-in (D-093).
  /// Gate volunteers may undo only their own, within 2 minutes. The server
  /// enforces this; the app only decides which Undo buttons to show.
  final bool isOrganizer;

  /// Can scan some festival sessions but not the main gate.
  final bool sessionsOnly;

  factory ScanEvent.fromRow(Map<String, dynamic> row) => ScanEvent(
    id: row['event_id'] as String,
    name: row['event_name'] as String,
    orgName: row['org_name'] as String,
    venue: row['venue'] as String?,
    startsAt: DateTime.parse(row['starts_at'] as String),
    endsAt: DateTime.parse(row['ends_at'] as String),
    isOrganizer: row['access'] == 'organizer',
    sessionsOnly: row['sessions_only'] as bool? ?? false,
  );
}
