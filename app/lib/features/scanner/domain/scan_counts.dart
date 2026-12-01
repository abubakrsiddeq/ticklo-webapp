/// "123/400 inside" at the top of the scanner (SCN-08), from `event_stats`
/// (main gate) or `session_counts` (one session).
class ScanCounts {
  const ScanCounts({required this.checkedIn, required this.total});

  final int checkedIn;
  final int total;

  int get percent => total == 0 ? 0 : (checkedIn * 100 / total).round();

  static ScanCounts? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return ScanCounts(
      checkedIn: (json['checked_in'] as num?)?.toInt() ?? 0,
      total: (json['total_tickets'] as num?)?.toInt() ?? 0,
    );
  }
}
