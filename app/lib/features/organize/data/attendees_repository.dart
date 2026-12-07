import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';

/// ORG-09: one ticket of the event on the organizer's Attendees list. Phone
/// numbers and emails are private to the team: kept in memory while the screen
/// is open, never saved on the phone (SECURITY.md).
class OrgAttendee {
  const OrgAttendee({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.requiresCard,
    required this.status,
    required this.source,
    required this.createdAt,
    this.university,
    this.phone,
    this.email,
    this.orderRef,
    this.orderId,
    this.serial,
    this.checkedInAt,
    this.atGate = false,
    this.checkedInBy,
    this.method,
    this.answers,
  });

  final String id;
  final String code;
  final String name;
  final String type;
  final bool requiresCard;

  /// valid, checked_in or cancelled.
  final String status;

  /// online or printed (paper).
  final String source;
  final DateTime createdAt;
  final String? university;
  final String? phone;
  final String? email;
  final String? orderRef;
  final String? orderId;
  final String? serial;
  final DateTime? checkedInAt;

  /// D-093: let in at the main gate, so the gate check-in can be undone.
  final bool atGate;
  final String? checkedInBy;
  final String? method;
  final Object? answers;

  bool get isIn => status == 'checked_in';
  bool get isPaper => source == 'printed';
  bool get isCancelled => status == 'cancelled';

  /// Same search as the website: name, ticket code, paper serial, order, or phone digits.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return name.toLowerCase().contains(q) ||
        code.toLowerCase().contains(q) ||
        (serial ?? '').toLowerCase().contains(q) ||
        (orderRef ?? '').toLowerCase().contains(q) ||
        (digits.length >= 4 && (phone ?? '').replaceAll(RegExp(r'\D'), '').contains(digits));
  }

  OrgAttendee copyWith({required String status, DateTime? checkedInAt, bool? atGate, String? method}) => OrgAttendee(
    id: id,
    code: code,
    name: name,
    type: type,
    requiresCard: requiresCard,
    status: status,
    source: source,
    createdAt: createdAt,
    university: university,
    phone: phone,
    email: email,
    orderRef: orderRef,
    orderId: orderId,
    serial: serial,
    checkedInAt: checkedInAt,
    atGate: atGate ?? this.atGate,
    checkedInBy: status == 'checked_in' ? checkedInBy : null,
    method: method,
    answers: answers,
  );
}

/// Paper serials look like QWL-0042 (serialLabel on the website).
String serialLabel(String prefix, int n) => '$prefix-${n.toString().padLeft(4, '0')}';

class AttendeesRepository {
  AttendeesRepository(this._db);
  final SupabaseClient _db;

  static const _select = '''
id, code, holder_name, holder_university, holder_phone, answers, status, checked_in_at, entry_at, checkin_method,
created_at, checked_in_by, source, serial_no,
ticket_types!inner ( name, requires_student_card ),
orders ( id, ref_code, buyer_phone, buyer_email ),
print_batches ( prefix )''';

  Future<List<OrgAttendee>> list(String eventId) async {
    // PostgREST sends at most 1000 rows at a time.
    final rows = <Map<String, dynamic>>[];
    const page = 1000;
    for (var from = 0; ; from += page) {
      final chunk = await _db
          .from('tickets')
          .select(_select)
          .eq('event_id', eventId)
          .order('holder_name')
          .order('id')
          .range(from, from + page - 1);
      rows.addAll(chunk);
      if (chunk.length < page || rows.length >= 20000) break;
    }
    final scannerIds = {
      for (final r in rows)
        if (r['checked_in_by'] != null) r['checked_in_by'] as String,
    };
    final names = <String, String>{};
    if (scannerIds.isNotEmpty) {
      try {
        final people = await _db.from('profiles').select('id, full_name').inFilter('id', scannerIds.toList());
        for (final p in people) {
          names[p['id'] as String] = (p['full_name'] as String?) ?? 'Team member';
        }
      } on Object {
        // Names are a nice-to-have; the list still works.
      }
    }
    return [
      for (final r in rows)
        () {
          final order = r['orders'] as Map?;
          final batch = r['print_batches'] as Map?;
          final type = r['ticket_types'] as Map?;
          final serialNo = (r['serial_no'] as num?)?.toInt();
          final serial = batch != null && serialNo != null ? serialLabel(batch['prefix'] as String, serialNo) : null;
          final by = r['checked_in_by'] as String?;
          return OrgAttendee(
            id: r['id'] as String,
            code: r['code'] as String? ?? '',
            name: (r['holder_name'] as String?)?.trim().isNotEmpty == true ? r['holder_name'] as String : 'Guest',
            type: type?['name'] as String? ?? 'Ticket',
            requiresCard: type?['requires_student_card'] == true,
            status: r['status'] as String? ?? 'valid',
            source: r['source'] as String? ?? 'online',
            createdAt: DateTime.parse(r['created_at'] as String),
            university: r['holder_university'] as String?,
            phone: (order?['buyer_phone'] as String?) ?? r['holder_phone'] as String?,
            email: order?['buyer_email'] as String?,
            orderRef: order?['ref_code'] as String?,
            orderId: order?['id'] as String?,
            serial: serial,
            checkedInAt: r['checked_in_at'] is String ? DateTime.parse(r['checked_in_at'] as String) : null,
            atGate: r['entry_at'] != null,
            checkedInBy: by == null ? null : (names[by] ?? 'Team member'),
            method: r['checkin_method'] as String?,
            answers: r['answers'],
          );
        }(),
    ];
  }
}

final attendeesRepositoryProvider = Provider((ref) => AttendeesRepository(ref.watch(supabaseClientProvider)));

final attendeesProvider = FutureProvider.autoDispose.family<List<OrgAttendee>, String>(
  (ref, eventId) => ref.watch(attendeesRepositoryProvider).list(eventId),
);
