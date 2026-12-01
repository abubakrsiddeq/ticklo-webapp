import 'package:ticklo/features/scanner/domain/scan_session.dart';

/// Which doors this person may scan at for one event (`my_scan_sessions`):
/// the main gate and/or some festival sessions.
class ScanDoors {
  const ScanDoors({required this.mainGate, required this.sessions});

  final bool mainGate;
  final List<ScanSession> sessions;

  bool get isEmpty => !mainGate && sessions.isEmpty;
  int get count => (mainGate ? 1 : 0) + sessions.length;

  /// The door to open straight away when there is no choice to make (like the
  /// web): only the main gate → main gate; only one session → that session.
  /// Returns null when the person must pick. `(sessionId: null)` = main gate.
  ({String? sessionId})? get onlyDoor {
    if (mainGate && sessions.isEmpty) return (sessionId: null);
    if (!mainGate && sessions.length == 1) return (sessionId: sessions.first.id);
    return null;
  }

  ScanSession? session(String id) {
    for (final s in sessions) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Sessions for the door picker: not ended first, then by start time.
  List<ScanSession> sortedSessions(DateTime now) => [...sessions]
    ..sort((a, b) {
      final ended = (a.hasEnded(now) ? 1 : 0) - (b.hasEnded(now) ? 1 : 0);
      return ended != 0 ? ended : a.startsAt.compareTo(b.startsAt);
    });

  factory ScanDoors.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const ScanDoors(mainGate: false, sessions: []);
    return ScanDoors(
      mainGate: json['event_entry'] == true,
      sessions: [
        for (final s in json['sessions'] as List<dynamic>? ?? const []) ScanSession.fromJson(s as Map<String, dynamic>),
      ],
    );
  }
}
