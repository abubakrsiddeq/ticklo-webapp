import 'package:ticklo/features/tickets/domain/ticket_event.dart';

/// What the ticket screen shows instead of (or with) the QR.
enum TicketDisplay {
  /// Show the QR.
  qr,

  /// Already scanned (single-entry ticket): "Used at 6:00 PM".
  used,

  /// The ticket or its event was cancelled.
  cancelled,

  /// Valid, but its QR is not saved on this phone yet (never online since booking).
  qrMissing,
}

/// One of the student's tickets (TKT-01). Saved on the phone with its QR
/// token so it opens without internet (D-037).
class Ticket {
  const Ticket({
    required this.id,
    required this.code,
    required this.status,
    required this.checkedInAt,
    required this.holderName,
    required this.ticketTypeName,
    required this.requiresStudentCard,
    required this.orderId,
    required this.createdAt,
    required this.event,
    this.qrToken,
  });

  final String id;

  /// Short human code, e.g. "TK-4F2A9C", shown under the QR.
  final String code;

  /// valid, checked_in or cancelled (ticket_status enum).
  final String status;
  final DateTime? checkedInAt;
  final String? holderName;
  final String ticketTypeName;
  final bool requiresStudentCard;
  final String? orderId;
  final DateTime createdAt;
  final TicketEvent event;

  /// The fixed signed QR content `T2.<id>.<signature>` from the ticket-token
  /// Edge Function. Signed on the server; the app never signs anything.
  final String? qrToken;

  bool get isMultiUse => event.hasSessions;

  /// What the badge shows: the event's cancellation wins over the ticket.
  String get effectiveStatus => event.isCancelled ? 'cancelled' : status;

  TicketDisplay get display {
    final s = effectiveStatus;
    if (s == 'cancelled') return TicketDisplay.cancelled;
    if (s == 'checked_in' && !isMultiUse) return TicketDisplay.used;
    return qrToken == null ? TicketDisplay.qrMissing : TicketDisplay.qr;
  }

  /// Whether the app should ask the server for this ticket's QR.
  bool needsQrToken(DateTime now) {
    if (qrToken != null || event.isCancelled || event.hasEnded(now)) return false;
    return status == 'valid' || (status == 'checked_in' && isMultiUse);
  }

  Ticket copyWith({String? status, DateTime? checkedInAt, String? qrToken}) => Ticket(
    id: id,
    code: code,
    status: status ?? this.status,
    checkedInAt: checkedInAt ?? this.checkedInAt,
    holderName: holderName,
    ticketTypeName: ticketTypeName,
    requiresStudentCard: requiresStudentCard,
    orderId: orderId,
    createdAt: createdAt,
    event: event,
    qrToken: qrToken ?? this.qrToken,
  );

  /// From a Supabase row (see TicketsRepository for the select).
  factory Ticket.fromRow(Map<String, dynamic> row, {required bool eventHasSessions, String? qrToken}) {
    final type = row['ticket_types'] as Map<String, dynamic>;
    return Ticket(
      id: row['id'] as String,
      code: row['code'] as String,
      status: row['status'] as String,
      checkedInAt: _date(row['checked_in_at']),
      holderName: row['holder_name'] as String?,
      ticketTypeName: type['name'] as String,
      requiresStudentCard: type['requires_student_card'] as bool? ?? false,
      orderId: row['order_id'] as String?,
      createdAt: DateTime.parse(row['created_at'] as String),
      event: TicketEvent.fromRow(row['events'] as Map<String, dynamic>, hasSessions: eventHasSessions),
      qrToken: qrToken,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'code': code,
    'status': status,
    'checked_in_at': checkedInAt?.toUtc().toIso8601String(),
    'holder_name': holderName,
    'ticket_type_name': ticketTypeName,
    'requires_student_card': requiresStudentCard,
    'order_id': orderId,
    'created_at': createdAt.toUtc().toIso8601String(),
    'event': event.toJson(),
    'qr_token': qrToken,
  };

  factory Ticket.fromJson(Map<String, dynamic> json) => Ticket(
    id: json['id'] as String,
    code: json['code'] as String,
    status: json['status'] as String,
    checkedInAt: _date(json['checked_in_at']),
    holderName: json['holder_name'] as String?,
    ticketTypeName: json['ticket_type_name'] as String,
    requiresStudentCard: json['requires_student_card'] as bool? ?? false,
    orderId: json['order_id'] as String?,
    createdAt: DateTime.parse(json['created_at'] as String),
    event: TicketEvent.fromJson(json['event'] as Map<String, dynamic>),
    qrToken: json['qr_token'] as String?,
  );
}

DateTime? _date(Object? v) => v is String ? DateTime.parse(v) : null;
