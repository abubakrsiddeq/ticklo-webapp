/// A festival session I run (my_managed_sessions, FES-12).
class ManagedSession {
  const ManagedSession({
    required this.id,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.endsAt,
    required this.eventId,
    required this.eventName,
    required this.orgName,
  });

  final String id;
  final String name;
  final String kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final String eventId;
  final String eventName;
  final String orgName;

  bool get isCompetition => kind == 'competition';

  factory ManagedSession.fromRow(Map<String, dynamic> r) => ManagedSession(
    id: r['session_id'] as String,
    name: r['session_name'] as String,
    kind: r['kind'] as String? ?? 'other',
    startsAt: DateTime.parse(r['starts_at'] as String),
    endsAt: DateTime.parse(r['ends_at'] as String),
    eventId: r['event_id'] as String,
    eventName: r['event_name'] as String,
    orgName: r['org_name'] as String? ?? '',
  );
}

/// Someone with a ticket for the session (session_attendees).
class SessionAttendee {
  const SessionAttendee({
    required this.ticketId,
    required this.code,
    required this.name,
    required this.ticketType,
    required this.serial,
    required this.phone,
    required this.answers,
    required this.checkedInAt,
    required this.cancelled,
  });

  final String ticketId;
  final String code;
  final String name;
  final String ticketType;
  final String? serial;
  final String? phone;
  final Map<String, dynamic> answers;
  final DateTime? checkedInAt;
  final bool cancelled;

  factory SessionAttendee.fromRow(Map<String, dynamic> r) => SessionAttendee(
    ticketId: r['ticket_id'] as String,
    code: r['code'] as String? ?? '',
    name: (r['holder_name'] as String?)?.trim().isNotEmpty == true
        ? r['holder_name'] as String
        : (r['buyer_name'] as String? ?? 'Guest'),
    ticketType: r['ticket_type'] as String? ?? '',
    serial: r['serial'] as String?,
    phone: r['buyer_phone'] as String?,
    answers: r['answers'] is Map<String, dynamic> ? r['answers'] as Map<String, dynamic> : const {},
    checkedInAt: r['session_checked_in_at'] is String ? DateTime.parse(r['session_checked_in_at'] as String) : null,
    cancelled: r['status'] == 'cancelled',
  );
}

/// A team registered for a competition (session_registrations).
class SessionTeam {
  const SessionTeam({
    required this.id,
    required this.teamName,
    required this.members,
    required this.status,
    required this.rejectReason,
    required this.leaderName,
    required this.leaderPhone,
    required this.orderStatus,
    required this.checkedIn,
    required this.tickets,
  });

  final String id;
  final String teamName;
  final List<String> members;
  final String status;
  final String? rejectReason;
  final String? leaderName;
  final String? leaderPhone;
  final String? orderStatus;
  final int checkedIn;
  final int tickets;

  factory SessionTeam.fromRow(Map<String, dynamic> r) => SessionTeam(
    id: r['id'] as String,
    teamName: r['team_name'] as String? ?? '',
    members: [
      for (final m in (r['members'] as List? ?? const []).whereType<Map<String, dynamic>>()) m['name'] as String? ?? '',
    ],
    status: r['status'] as String? ?? 'pending',
    rejectReason: r['reject_reason'] as String?,
    leaderName: r['leader_name'] as String?,
    leaderPhone: r['leader_phone'] as String?,
    orderStatus: r['order_status'] as String?,
    checkedIn: (r['checked_in'] as num?)?.toInt() ?? 0,
    tickets: (r['tickets'] as num?)?.toInt() ?? 0,
  );
}
