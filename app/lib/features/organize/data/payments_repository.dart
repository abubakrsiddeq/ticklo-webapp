import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';

/// Payments tabs, same as the website's (PAY-06).
enum PayTab {
  review('To check', ['under_review']),
  approved('Approved', ['approved']),
  rejected('Rejected', ['rejected']),
  waiting('Awaiting payment', ['awaiting_payment']);

  const PayTab(this.label, this.statuses);
  final String label;
  final List<String> statuses;
}

/// The newest payment screenshot of an order.
class PayProof {
  const PayProof({
    required this.id,
    required this.status,
    required this.createdAt,
    this.transactionId,
    this.senderName,
    this.hasScreenshot = false,
    this.hasCard = false,
    this.isDuplicate = false,
    this.duplicateOrderIds = const [],
    this.duplicateReasons = const [],
    this.accountKind,
    this.accountBank,
    this.accountNumber,
  });

  final String id;
  final String status;
  final DateTime createdAt;
  final String? transactionId;
  final String? senderName;
  final bool hasScreenshot;
  final bool hasCard;

  /// PAY-09: same transaction ID or the same screenshot as another order.
  final bool isDuplicate;
  final List<String> duplicateOrderIds;
  final List<String> duplicateReasons;
  final String? accountKind;
  final String? accountBank;
  final String? accountNumber;

  /// Same as accountLabel on the website.
  String? get accountLabel => switch (accountKind) {
    null => null,
    'bank' => accountBank?.isNotEmpty == true ? accountBank! : 'Bank account',
    'wallet' => accountBank?.isNotEmpty == true ? accountBank! : 'Mobile wallet',
    'jazzcash' => 'JazzCash',
    'easypaisa' => 'Easypaisa',
    final k => k,
  };

  String get duplicateWhy => [
    for (final r in duplicateReasons) r == 'transaction_id' ? 'the same transaction ID' : 'the same screenshot',
  ].join(' and ');

  factory PayProof.fromRow(Map<String, dynamic> r) {
    final acc = r['payment_accounts'];
    return PayProof(
      id: r['id'] as String,
      status: r['status'] as String? ?? 'pending',
      createdAt: DateTime.parse(r['created_at'] as String),
      transactionId: r['transaction_id'] as String?,
      senderName: r['sender_name'] as String?,
      hasScreenshot: r['screenshot_path'] != null,
      hasCard: r['student_card_path'] != null,
      isDuplicate: r['is_possible_duplicate'] == true,
      duplicateOrderIds: [for (final x in (r['duplicate_order_ids'] as List?) ?? const []) '$x'],
      duplicateReasons: [for (final x in (r['duplicate_reasons'] as List?) ?? const []) '$x'],
      accountKind: acc is Map ? acc['kind'] as String? : null,
      accountBank: acc is Map ? acc['bank_name'] as String? : null,
      accountNumber: acc is Map ? acc['account_number'] as String? : null,
    );
  }
}

/// One order on the Payments screens (organizers only, RLS).
class PayOrder {
  const PayOrder({
    required this.id,
    required this.refCode,
    required this.status,
    required this.totalPaisa,
    required this.ticketCount,
    required this.buyerName,
    required this.buyerPhone,
    required this.createdAt,
    required this.items,
    this.buyerEmail,
    this.submittedAt,
    this.holdExpiresAt,
    this.rejectReason,
    this.requiresStudentCard = false,
    this.discountPaisa = 0,
    this.referralSource,
    this.sellerName,
    this.sellerCode,
    this.promoCode,
    this.teamName,
    this.teamMembers,
    this.teamSession,
    this.proof,
  });

  final String id;
  final String refCode;
  final String status;
  final int totalPaisa;
  final int ticketCount;
  final String buyerName;
  final String buyerPhone;
  final String? buyerEmail;
  final DateTime createdAt;
  final DateTime? submittedAt;
  final DateTime? holdExpiresAt;
  final String? rejectReason;
  final bool requiresStudentCard;
  final int discountPaisa;
  final String? referralSource;
  final String? sellerName;
  final String? sellerCode;
  final String? promoCode;
  final String? teamName;
  final int? teamMembers;
  final String? teamSession;
  final List<({int qty, String name})> items;
  final PayProof? proof;

  bool get isDuplicate => proof?.isDuplicate ?? false;
  bool get toCheck => status == 'under_review';
  String get itemsLabel => items.map((i) => '${i.qty}x ${i.name}').join(', ');

  static const select = '''
id, ref_code, status, total_paisa, ticket_count, buyer_name, buyer_phone, buyer_email, created_at, submitted_at,
hold_expires_at, reject_reason, requires_student_card, discount_paisa, referral_source,
print_sellers ( name, ref_code ), promo_codes ( code ),
team_registrations ( team_name, member_count, event_sessions!inner ( name ) ),
order_items ( quantity, ticket_types!inner ( name ) ),
payment_proofs ( id, status, transaction_id, sender_name, screenshot_path, student_card_path, created_at,
  is_possible_duplicate, duplicate_order_ids, duplicate_reasons, reject_reason,
  payment_accounts ( kind, bank_name, account_number ) )''';

  factory PayOrder.fromRow(Map<String, dynamic> r) {
    final proofs = [for (final p in (r['payment_proofs'] as List?) ?? const []) Map<String, dynamic>.from(p as Map)]
      ..sort((a, b) => (b['created_at'] as String).compareTo(a['created_at'] as String));
    final seller = r['print_sellers'];
    final promo = r['promo_codes'];
    // One-to-one in the schema; PostgREST may still send a list.
    final rawTeam = r['team_registrations'];
    final team = rawTeam is List ? (rawTeam.isEmpty ? null : rawTeam.first) : rawTeam;
    DateTime? at(String k) => r[k] is String ? DateTime.parse(r[k] as String) : null;
    return PayOrder(
      id: r['id'] as String,
      refCode: r['ref_code'] as String? ?? '',
      status: r['status'] as String,
      totalPaisa: (r['total_paisa'] as num?)?.toInt() ?? 0,
      ticketCount: (r['ticket_count'] as num?)?.toInt() ?? 0,
      buyerName: r['buyer_name'] as String? ?? 'Buyer',
      buyerPhone: r['buyer_phone'] as String? ?? '',
      buyerEmail: r['buyer_email'] as String?,
      createdAt: DateTime.parse(r['created_at'] as String),
      submittedAt: at('submitted_at'),
      holdExpiresAt: at('hold_expires_at'),
      rejectReason: r['reject_reason'] as String?,
      requiresStudentCard: r['requires_student_card'] == true,
      discountPaisa: (r['discount_paisa'] as num?)?.toInt() ?? 0,
      referralSource: r['referral_source'] as String?,
      sellerName: seller is Map ? seller['name'] as String? : null,
      sellerCode: seller is Map ? seller['ref_code'] as String? : null,
      promoCode: promo is Map ? promo['code'] as String? : null,
      teamName: team is Map ? team['team_name'] as String? : null,
      teamMembers: team is Map ? (team['member_count'] as num?)?.toInt() : null,
      teamSession: team is Map && team['event_sessions'] is Map
          ? (team['event_sessions'] as Map)['name'] as String?
          : null,
      items: [
        for (final i in (r['order_items'] as List?) ?? const [])
          (
            qty: ((i as Map)['quantity'] as num?)?.toInt() ?? 1,
            name: (i['ticket_types'] as Map?)?['name'] as String? ?? 'Ticket',
          ),
      ],
      proof: proofs.isEmpty ? null : PayProof.fromRow(proofs.first),
    );
  }
}

/// Another order that used the same transaction ID or screenshot.
class DuplicateMatch {
  const DuplicateMatch({
    required this.id,
    required this.refCode,
    required this.buyerName,
    required this.status,
    required this.totalPaisa,
    required this.createdAt,
    required this.sameEvent,
  });
  final String id;
  final String refCode;
  final String buyerName;
  final String status;
  final int totalPaisa;
  final DateTime createdAt;
  final bool sameEvent;
}

class PaymentsRepository {
  PaymentsRepository(this._db, this._actions);
  final SupabaseClient _db;
  final OrgActions _actions;

  Future<List<PayOrder>> list(String eventId, PayTab tab) async {
    final rows = await _db
        .from('orders')
        .select(PayOrder.select)
        .eq('event_id', eventId)
        .inFilter('status', tab.statuses)
        .order(tab == PayTab.review ? 'submitted_at' : 'created_at', ascending: tab == PayTab.review)
        .limit(100);
    return [for (final r in rows) PayOrder.fromRow(r)];
  }

  Future<PayOrder?> order(String eventId, String orderId) async {
    final r = await _db.from('orders').select(PayOrder.select).eq('event_id', eventId).eq('id', orderId).maybeSingle();
    return r == null ? null : PayOrder.fromRow(r);
  }

  /// Counts for the tab chips (head requests, no rows).
  Future<Map<PayTab, int>> counts(String eventId) async {
    final n = await Future.wait([
      for (final t in PayTab.values) _db.from('orders').count().eq('event_id', eventId).inFilter('status', t.statuses),
    ]);
    return {for (final (i, t) in PayTab.values.indexed) t: n[i]};
  }

  /// RLS only shows orders of my own societies' events; others are left out.
  Future<List<DuplicateMatch>> duplicates(String eventId, List<String> ids) async {
    if (ids.isEmpty) return const [];
    final rows = await _db
        .from('orders')
        .select('id, event_id, ref_code, buyer_name, status, total_paisa, created_at')
        .inFilter('id', ids);
    return [
      for (final d in rows)
        DuplicateMatch(
          id: d['id'] as String,
          refCode: d['ref_code'] as String? ?? '',
          buyerName: d['buyer_name'] as String? ?? 'Buyer',
          status: d['status'] as String,
          totalPaisa: (d['total_paisa'] as num?)?.toInt() ?? 0,
          createdAt: DateTime.parse(d['created_at'] as String),
          sameEvent: d['event_id'] == eventId,
        ),
    ];
  }

  /// Short-lived links to the private screenshot and student card (NFR-15).
  Future<({String? screenshot, String? card})> proofImages(String orgSlug, String proofId) async {
    final res = await _actions.run('orders.proofUrls', [orgSlug, proofId]);
    final d = res.data;
    if (d is! Map) return (screenshot: null, card: null);
    return (screenshot: d['screenshot'] as String?, card: d['card'] as String?);
  }
}

final paymentsRepositoryProvider = Provider(
  (ref) => PaymentsRepository(ref.watch(supabaseClientProvider), ref.watch(orgActionsProvider)),
);

final paymentsProvider = FutureProvider.autoDispose.family<List<PayOrder>, ({String eventId, PayTab tab})>(
  (ref, k) => ref.watch(paymentsRepositoryProvider).list(k.eventId, k.tab),
);

final paymentCountsProvider = FutureProvider.autoDispose.family<Map<PayTab, int>, String>(
  (ref, eventId) => ref.watch(paymentsRepositoryProvider).counts(eventId),
);

final payOrderProvider = FutureProvider.autoDispose.family<PayOrder?, ({String eventId, String orderId})>(
  (ref, k) => ref.watch(paymentsRepositoryProvider).order(k.eventId, k.orderId),
);

final duplicatesProvider = FutureProvider.autoDispose.family<List<DuplicateMatch>, ({String eventId, String ids})>(
  (ref, k) => ref.watch(paymentsRepositoryProvider).duplicates(k.eventId, k.ids.isEmpty ? const [] : k.ids.split(',')),
);

final proofImagesProvider = FutureProvider.autoDispose
    .family<({String? screenshot, String? card}), ({String org, String proofId})>(
      (ref, k) => ref.watch(paymentsRepositoryProvider).proofImages(k.org, k.proofId),
    );
