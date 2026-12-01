/// One row in "Find by name" (`scanner_attendees` / `scanner_session_attendees`).
/// Personal data (name, phone digits, university): kept in memory only while
/// the list is open, never saved on the phone (SECURITY.md).
class Attendee {
  const Attendee({
    required this.ticketId,
    required this.code,
    required this.holderName,
    required this.ticketType,
    required this.requiresStudentCard,
    required this.status,
    required this.checkedInAt,
    required this.serial,
    required this.phoneLast4,
    required this.university,
  });

  final String ticketId;
  final String code;
  final String holderName;
  final String ticketType;
  final bool requiresStudentCard;

  /// valid or checked_in (for a session list: checked in to that session).
  final String status;
  final DateTime? checkedInAt;
  final String? serial;
  final String? phoneLast4;
  final String? university;

  bool get isUsed => status != 'valid';

  /// Same search as the web: name, code or paper serial contain the text, or
  /// the last 4 phone digits match exactly.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return holderName.toLowerCase().contains(q) ||
        code.toLowerCase().contains(q) ||
        (serial ?? '').toLowerCase().contains(q) ||
        phoneLast4 == q;
  }

  Attendee copyWith({required String status, DateTime? checkedInAt}) => Attendee(
    ticketId: ticketId,
    code: code,
    holderName: holderName,
    ticketType: ticketType,
    requiresStudentCard: requiresStudentCard,
    status: status,
    checkedInAt: checkedInAt,
    serial: serial,
    phoneLast4: phoneLast4,
    university: university,
  );

  /// For a session list, "used" means checked in to this session.
  factory Attendee.fromRow(Map<String, dynamic> row, {required bool forSession}) {
    final at = row['checked_in_at'];
    final checkedInAt = at is String ? DateTime.tryParse(at) : null;
    return Attendee(
      ticketId: row['ticket_id'] as String,
      code: row['code'] as String? ?? '',
      holderName: row['holder_name'] as String? ?? 'Guest',
      ticketType: row['ticket_type'] as String? ?? '',
      requiresStudentCard: row['requires_student_card'] == true,
      status: forSession ? (checkedInAt != null ? 'checked_in' : 'valid') : row['status'] as String? ?? 'valid',
      checkedInAt: checkedInAt,
      serial: row['serial'] as String?,
      phoneLast4: row['phone_last4'] as String?,
      university: row['university'] as String?,
    );
  }
}
