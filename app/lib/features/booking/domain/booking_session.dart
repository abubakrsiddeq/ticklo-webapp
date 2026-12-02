import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

/// A festival session as booking needs it (D-044, D-069): when it runs,
/// whether passes open it, and the details its tickets ask.
class BookingSession {
  const BookingSession({
    required this.id,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.passAccess,
    required this.fields,
  });

  final String id;
  final String name;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool passAccess;

  /// The session's ticket form (built-in details and its own questions).
  final List<FormFieldDef> fields;

  bool get isCompetition => kind == 'competition';
  bool overlaps(BookingSession o) => startsAt.isBefore(o.endsAt) && o.startsAt.isBefore(endsAt);

  /// From an event_schedule row (web: ticketFieldsOf(x.form, {names, university, questions})).
  factory BookingSession.fromRow(Map<String, dynamic> row) {
    final form = row['form'];
    final member = form is Map<String, dynamic> ? form['member'] : null;
    return BookingSession(
      id: row['id'] as String,
      name: row['name'] as String,
      kind: row['kind'] as String? ?? 'other',
      startsAt: DateTime.parse(row['starts_at'] as String),
      endsAt: DateTime.parse(row['ends_at'] as String),
      passAccess: row['pass_access'] == true,
      fields: member is List && member.isNotEmpty
          ? [for (final f in member) FormFieldDef.fromJson(f as Map<String, dynamic>)]
          : legacySessionFields(
              names: row['attendee_names'] as String?,
              university: row['attendee_university'] as String?,
              questions: row['questions'],
            ),
    );
  }
}
