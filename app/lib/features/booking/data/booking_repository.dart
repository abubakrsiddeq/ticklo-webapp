import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/api/app_api.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/booking/domain/booked_order.dart';
import 'package:ticklo/features/booking/domain/booking_cart.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/booking_session.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/domain/code_preview.dart';
import 'package:ticklo/features/booking/domain/order_report.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

/// The student's profile details a booking may need (buyer name and phone).
class BuyerProfile {
  const BuyerProfile({required this.fullName, required this.phone});
  final String? fullName;
  final String? phone;

  /// The website asks for name and mobile number when the profile lacks them.
  bool get needsDetails => (fullName ?? '').trim().isEmpty || (phone ?? '').trim().isEmpty;
}

/// Booking (D-105). Reading the event and the student's own orders goes
/// straight to Supabase (RLS). Everything that changes money or tickets goes
/// through the website's /api/app routes, which run the same code as the
/// website: create_order, code checks, the payment screenshot (type, size and
/// hash checked on the server) and the emails. The app never decides a price
/// or approves anything.
class BookingRepository {
  BookingRepository(this._db, this._api);

  final SupabaseClient _db;
  final AppApi _api;

  Future<BookingEvent?> loadEvent(String eventId) async {
    final event = await _db
        .from('events')
        .select(
          'id, name, slug, status, starts_at, ends_at, max_tickets_per_order, sales_paused_at, format, '
          'ticket_form, attendee_names, attendee_university, '
          'organizations!inner ( slug, name, status, deleted_at )',
        )
        .eq('id', eventId)
        .maybeSingle();
    if (event == null) return null;

    final (types, availability, schedule, access) = await (
      _db
          .from('ticket_types')
          .select(
            'id, name, description, price_paisa, early_price_paisa, early_until, requires_student_card, '
            'sale_starts_at, sale_ends_at, registration_session_id, all_sessions',
          )
          .eq('event_id', eventId)
          .order('sort_order')
          .order('created_at'),
      _db.rpc<List<dynamic>>('event_availability', params: {'p_event_id': eventId}),
      _db.rpc<List<dynamic>>('event_schedule', params: {'p_event_id': eventId}),
      _db
          .from('ticket_type_sessions')
          .select('ticket_type_id, session_id, ticket_types!inner ( event_id )')
          .eq('ticket_types.event_id', eventId),
    ).wait;
    final sessionIdsOf = <String, List<String>>{};
    for (final a in access.cast<Map<String, dynamic>>()) {
      sessionIdsOf.putIfAbsent(a['ticket_type_id'] as String, () => []).add(a['session_id'] as String);
    }
    final sessions = schedule.cast<Map<String, dynamic>>().map(BookingSession.fromRow).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));

    final remaining = {
      for (final a in availability.cast<Map<String, dynamic>>())
        a['ticket_type_id'] as String: (a['remaining'] as num?)?.toInt() ?? 0,
    };
    final org = event['organizations'] as Map<String, dynamic>;
    return BookingEvent(
      id: event['id'] as String,
      name: event['name'] as String,
      webPath: '/e/${org['slug']}/${event['slug']}',
      societyName: org['name'] as String,
      startsAt: DateTime.parse(event['starts_at'] as String),
      endsAt: DateTime.parse(event['ends_at'] as String),
      status: event['status'] as String,
      maxPerOrder: (event['max_tickets_per_order'] as num?)?.toInt() ?? 10,
      paused: event['sales_paused_at'] != null || org['status'] == 'suspended' || org['deleted_at'] != null,
      hasSessions: event['format'] == 'festival' || sessions.isNotEmpty,
      sessions: sessions,
      fields: ticketFieldsOf(
        event['ticket_form'],
        names: event['attendee_names'] as String?,
        university: event['attendee_university'] as String?,
      ),
      ticketTypes: [
        // D-044: competition entry fees are paid through team registration, not here
        for (final t in types)
          if (t['registration_session_id'] == null)
            BookingTicketType.fromRow(
              t,
              remaining: remaining[t['id']] ?? 0,
              sessionIds: sessionIdsOf[t['id']] ?? const [],
            ),
      ],
    );
  }

  Future<BuyerProfile> loadProfile(String userId) async {
    final p = await _db.from('profiles').select('full_name, phone').eq('id', userId).maybeSingle();
    return BuyerProfile(fullName: p?['full_name'] as String?, phone: p?['phone'] as String?);
  }

  Future<CodePreview> checkCode(String eventId, String code) async {
    final res = await _call(() => _api.postJson('/codes', {'event_id': eventId, 'code': code}));
    return CodePreview.fromJson(res.data! as Map<String, dynamic>);
  }

  Future<BookedOrder> book({
    required BookingCart cart,
    required ({String fullName, String phone})? buyer,
    required String? code,
    String? ref,
  }) async {
    final res = await _call(
      () => _api.postJson('/orders', {
        'event_id': cart.event.id,
        'items': cart.items,
        'buyer': buyer == null ? null : {'full_name': buyer.fullName, 'phone': buyer.phone},
        'code': code,
        // D-132: ambassador link opened in the app (the website ignores it when not valid)
        'ref': ref,
        'attendees': cart.attendees,
      }),
    );
    return BookedOrder.fromJson(res.data! as Map<String, dynamic>);
  }

  /// One of the student's own orders (the query is also filtered by user id).
  Future<CheckoutOrder?> loadOrder(String orderId, String userId) async {
    final o = await _db
        .from('orders')
        .select(
          'id, ref_code, status, total_paisa, discount_paisa, ticket_count, hold_expires_at, requires_student_card, '
          'reject_reason, event_id, '
          'events!inner ( id, name, slug, status, starts_at, ends_at, organizations!inner ( slug, name ) ), '
          'order_items ( quantity, ticket_types!inner ( name, sale_ends_at ) )',
        )
        .eq('id', orderId)
        .eq('user_id', userId)
        .maybeSingle();
    if (o == null) return null;

    final (links, proofs) = await (
      _db
          .from('event_payment_accounts')
          .select('payment_accounts!inner ( id, kind, bank_name, account_title, account_number, iban, is_active )')
          .eq('event_id', o['event_id'] as String),
      _db
          .from('payment_proofs')
          .select('status, reject_reason, created_at')
          .eq('order_id', orderId)
          .order('created_at', ascending: false),
    ).wait;

    final ev = o['events'] as Map<String, dynamic>;
    final org = ev['organizations'] as Map<String, dynamic>;
    final first = proofs.isEmpty ? null : proofs.first;
    return CheckoutOrder(
      id: o['id'] as String,
      refCode: o['ref_code'] as String,
      status: o['status'] as String,
      totalPaisa: (o['total_paisa'] as num).toInt(),
      discountPaisa: (o['discount_paisa'] as num?)?.toInt() ?? 0,
      ticketCount: (o['ticket_count'] as num?)?.toInt() ?? 0,
      holdExpiresAt: o['hold_expires_at'] is String ? DateTime.parse(o['hold_expires_at'] as String) : null,
      requiresStudentCard: o['requires_student_card'] == true,
      rejectReason: o['reject_reason'] as String?,
      eventId: ev['id'] as String,
      eventName: ev['name'] as String,
      eventStatus: ev['status'] as String,
      eventStartsAt: DateTime.parse(ev['starts_at'] as String),
      eventEndsAt: DateTime.parse(ev['ends_at'] as String),
      societyName: org['name'] as String,
      eventWebPath: '/e/${org['slug']}/${ev['slug']}',
      lines: [
        for (final i in (o['order_items'] as List<dynamic>).cast<Map<String, dynamic>>())
          OrderLine(
            ticketTypeName: (i['ticket_types'] as Map<String, dynamic>)['name'] as String,
            quantity: (i['quantity'] as num).toInt(),
            saleEndsAt: (i['ticket_types'] as Map<String, dynamic>)['sale_ends_at'] is String
                ? DateTime.parse((i['ticket_types'] as Map<String, dynamic>)['sale_ends_at'] as String)
                : null,
          ),
      ],
      accounts: [
        for (final l in links)
          if ((l['payment_accounts'] as Map<String, dynamic>)['is_active'] == true)
            PaymentAccount.fromRow(l['payment_accounts'] as Map<String, dynamic>),
      ],
      proofCount: proofs.length,
      lastProof: first == null
          ? null
          : LastProof(status: first['status'] as String, rejectReason: first['reject_reason'] as String?),
    );
  }

  /// PAY-04: sends the screenshot (and student card) to the website, which checks
  /// the real file type and size and computes the image hash itself.
  /// Returns whether it looks like a duplicate of another payment.
  Future<bool> submitProof({
    required String orderId,
    required String transactionId,
    required String senderName,
    required String? paymentAccountId,
    required XFile? screenshot,
    required XFile? studentCard,
  }) async {
    final files = <http.MultipartFile>[
      if (screenshot != null) await _file('screenshot', screenshot),
      if (studentCard != null) await _file('student_card', studentCard),
    ];
    final res = await _call(
      () => _api.postForm(
        '/orders/$orderId/proof',
        fields: {
          'transaction_id': transactionId.trim(),
          'sender_name': senderName.trim(),
          'payment_account_id': paymentAccountId ?? '',
        },
        files: files,
      ),
    );
    final data = res.data;
    return data is Map<String, dynamic> && data['possibleDuplicate'] == true;
  }

  /// ADM-04 reports on this order, newest first (RLS: only my own).
  Future<List<OrderReport>> reports(String orderId) async {
    final rows = await _db
        .from('disputes')
        .select('status, message, admin_note, created_at')
        .eq('order_id', orderId)
        .order('created_at', ascending: false);
    return rows.map(OrderReport.fromRow).toList();
  }

  /// "I sent the money but it is not approved": the TickLO team looks into it.
  /// One open report per order (database rule); 10 to 2000 characters.
  Future<void> report({required String orderId, required String userId, required String message}) async {
    try {
      await _db.from('disputes').insert({'order_id': orderId, 'user_id': userId, 'message': message.trim()});
    } on PostgrestException catch (e) {
      if (e.code == '23505') throw BookingFailure('You already reported this order. TickLO will get back to you.');
      throw BookingFailure('Could not send your report. Please try again.');
    }
  }

  Future<void> cancel(String orderId) => _call(() => _api.postJson('/orders/$orderId/cancel', const {}));

  Future<http.MultipartFile> _file(String field, XFile file) async {
    final bytes = await file.readAsBytes();
    final name = file.name.isNotEmpty ? file.name : '$field.jpg';
    final lower = name.toLowerCase();
    final type = lower.endsWith('.png')
        ? MediaType('image', 'png')
        : lower.endsWith('.webp')
        ? MediaType('image', 'webp')
        : MediaType('image', 'jpeg');
    // The server sniffs the real type from the bytes; this is only a hint.
    return http.MultipartFile.fromBytes(field, bytes, filename: name, contentType: type);
  }

  /// Runs an /api/app call and turns every problem into a [BookingFailure].
  Future<ApiResult> _call(Future<ApiResult> Function() call) async {
    final ApiResult res;
    try {
      res = await call();
    } on ApiFailure catch (e) {
      throw BookingFailure(e.message, websiteOutdated: e.kind == ApiFailureKind.websiteOutdated);
    }
    if (!res.ok) {
      throw BookingFailure(res.error ?? 'Something went wrong. Please try again.', fieldErrors: res.fieldErrors);
    }
    return res;
  }
}

final bookingRepositoryProvider = Provider(
  (ref) => BookingRepository(ref.watch(supabaseClientProvider), ref.watch(appApiProvider)),
);
