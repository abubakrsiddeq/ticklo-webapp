import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_decision.dart';
import 'package:ticklo/features/organize/domain/report_logic.dart';

/// An open invite to this society's team (org_invites; RLS shows a Member only
/// the gate volunteer invites).
class OrgInvite {
  const OrgInvite({
    required this.id,
    required this.email,
    required this.role,
    required this.createdAt,
    required this.expiresAt,
  });
  final String id;
  final String email;
  final String role;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool expired(DateTime now) => expiresAt.isBefore(now);

  factory OrgInvite.fromRow(Map<String, dynamic> r) => OrgInvite(
    id: r['id'] as String,
    email: r['email'] as String? ?? '',
    role: r['role'] as String? ?? 'scanner',
    createdAt: DateTime.parse(r['created_at'] as String),
    expiresAt: DateTime.parse(r['expires_at'] as String),
  );
}

/// The owner's open hand-over request (org_owner_transfer RPC, D-093).
class OwnerTransfer {
  const OwnerTransfer({required this.id, required this.toName, required this.expiresAt});
  final String id;
  final String toName;
  final DateTime expiresAt;

  static OwnerTransfer? fromJson(Object? j) {
    if (j is! Map || j['id'] == null) return null;
    return OwnerTransfer(
      id: j['id'] as String,
      toName: (j['to_name'] as String?) ?? (j['to_email'] as String?) ?? 'the new owner',
      expiresAt: DateTime.parse(j['expires_at'] as String),
    );
  }
}

/// Everything the Team screen shows (same reads as the website's team page).
class SocietyTeam {
  const SocietyTeam({required this.org, required this.people, required this.invites, this.transfer});
  final Org org;
  final List<TeamPerson> people;
  final List<OrgInvite> invites;
  final OwnerTransfer? transfer;
}

/// A society payment account with whether students see it.
typedef OrgAccountRow = ({PaymentAccount account, bool active});

/// The society head as the owner saved it (organization_heads, owner only).
class OrgHead {
  const OrgHead({required this.isSubmitter, required this.name, required this.phone, required this.email});
  final bool isSubmitter;
  final String name;
  final String phone;
  final String email;
}

/// What the Society profile screen edits.
class SocietyProfile {
  const SocietyProfile({required this.org, required this.type, required this.referred, this.head});
  final Org org;

  /// society or department.
  final String type;

  /// A TickLO ambassador code is already on the society (AMB-14).
  final bool referred;
  final OrgHead? head;

  /// AMB-14: the owner may add the code once, in the first 30 days.
  int? referralDaysLeft(DateTime now) {
    if (!org.isOwner || referred || org.createdAt == null) return null;
    final left = org.createdAt!.add(const Duration(days: 30)).difference(now);
    if (left.isNegative) return null;
    return (left.inHours / 24).ceil().clamp(1, 30);
  }
}

/// A page of the society (or event) history (org_decision_history RPC).
class HistoryQuery {
  const HistoryQuery({
    required this.society,
    this.event,
    this.filter = HistoryFilter.all,
    this.result = HistoryResult.all,
    this.q = '',
    this.limit = historyPageSize,
  });
  final String society;

  /// An event slug: that event's history only.
  final String? event;
  final HistoryFilter filter;
  final HistoryResult result;
  final String q;
  final int limit;

  HistoryQuery copyWith({HistoryFilter? filter, HistoryResult? result, String? q, int? limit}) => HistoryQuery(
    society: society,
    event: event,
    filter: filter ?? this.filter,
    result: result ?? this.result,
    q: q ?? this.q,
    limit: limit ?? (filter != null || result != null || q != null ? historyPageSize : this.limit),
  );

  @override
  bool operator ==(Object other) =>
      other is HistoryQuery &&
      other.society == society &&
      other.event == event &&
      other.filter == filter &&
      other.result == result &&
      other.q == q &&
      other.limit == limit;

  @override
  int get hashCode => Object.hash(society, event, filter, result, q, limit);
}

const historyPageSize = 50;

class HistoryPage {
  const HistoryPage({required this.org, required this.rows, required this.total, required this.eventSlugs});
  final Org org;
  final List<OrgDecision> rows;
  final int total;

  /// event id → slug, to open the event (or the payment) from a row.
  final Map<String, String> eventSlugs;
}

/// D-133 reads for the society pages (team, accounts, profile, history) and
/// the event report. Row Level Security decides what each role sees, the same
/// as on the website; changes go through OrgActions.
class SocietyRepository {
  SocietyRepository(this._db);
  final SupabaseClient _db;

  Future<SocietyTeam> team(Org org) async {
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('org_team', params: {'p_org_id': org.id}),
      _db
          .from('org_invites')
          .select('id, email, role, created_at, expires_at')
          .eq('org_id', org.id)
          .isFilter('accepted_at', null)
          .isFilter('revoked_at', null)
          .order('created_at', ascending: false),
      if (org.isOwner) _db.rpc<Object?>('org_owner_transfer', params: {'p_org_id': org.id}),
    ]);
    final people = [
      for (final p in (r[0] as List? ?? const [])) TeamPerson.fromRow((p as Map).cast<String, dynamic>()),
    ];
    // Owner first, then Members, then gate volunteers (as in the design).
    const order = {'owner': 0, 'member': 1, 'scanner': 2};
    people.sort((a, b) => (order[a.role] ?? 3).compareTo(order[b.role] ?? 3));
    return SocietyTeam(
      org: org,
      people: people,
      invites: [for (final i in r[1] as List) OrgInvite.fromRow((i as Map).cast<String, dynamic>())],
      transfer: org.isOwner ? OwnerTransfer.fromJson(r[2]) : null,
    );
  }

  /// Every account, turned off ones too (the owner's page).
  Future<List<OrgAccountRow>> accounts(String orgId) async {
    final rows = await _db
        .from('payment_accounts')
        .select('id, kind, bank_name, account_title, account_number, iban, is_active')
        .eq('org_id', orgId)
        .order('created_at');
    return [for (final a in rows) (account: PaymentAccount.fromRow(a), active: a['is_active'] != false)];
  }

  Future<SocietyProfile> profile(Org org) async {
    final r = await Future.wait<Object?>([
      _db.from('organizations').select('type, referred_by').eq('id', org.id).maybeSingle(),
      if (org.isOwner)
        _db.from('organization_heads').select('is_submitter, name, phone, email').eq('org_id', org.id).maybeSingle(),
    ]);
    final row = r[0] as Map<String, dynamic>?;
    final head = org.isOwner ? r[1] as Map<String, dynamic>? : null;
    return SocietyProfile(
      org: org,
      type: row?['type'] as String? ?? 'society',
      referred: row?['referred_by'] != null,
      head: head == null
          ? null
          : OrgHead(
              isSubmitter: head['is_submitter'] == true,
              name: head['name'] as String? ?? '',
              phone: head['phone'] as String? ?? '',
              email: head['email'] as String? ?? '',
            ),
    );
  }

  Future<HistoryPage> history(Org org, HistoryQuery q, {String? eventId}) async {
    final rows = await _db.rpc<List<dynamic>>(
      'org_decision_history',
      params: {
        'p_org_id': org.id,
        'p_actions': historyActions(q.filter, q.result, forEvent: eventId != null),
        'p_event_id': eventId,
        'p_q': cleanHistorySearch(q.q).isEmpty ? null : cleanHistorySearch(q.q),
        'p_limit': q.limit,
        'p_offset': 0,
      },
    );
    final list = [for (final r in rows) OrgDecision.fromRow((r as Map).cast<String, dynamic>())];
    final ids = {for (final d in list) ?d.eventId};
    final slugs = <String, String>{};
    if (ids.isNotEmpty) {
      final evs = await _db.from('events').select('id, slug').inFilter('id', ids.toList());
      for (final e in evs) {
        slugs[e['id'] as String] = e['slug'] as String;
      }
    }
    final total = rows.isEmpty ? 0 : ((rows.first as Map)['total_count'] as num?)?.toInt() ?? list.length;
    return HistoryPage(org: org, rows: list, total: total, eventSlugs: slugs);
  }

  /// ORG-12: what the report adds to the event overview (orders by account and
  /// ticket type, paper printing cost, ambassadors and promo codes).
  Future<ReportData> report(String eventId) async {
    final r = await Future.wait<Object?>([
      _db
          .from('orders')
          .select(
            'id, ref_code, buyer_name, buyer_phone, total_paisa, ticket_count, approved_at, discount_paisa, '
            'print_sellers ( name, ref_code ), promo_codes ( code ), '
            'order_items ( quantity, unit_price_paisa, ticket_types!inner ( name ) ), '
            'payment_proofs ( status, transaction_id, created_at, payment_accounts ( id, kind, bank_name, account_title, account_number, iban ) )',
          )
          .eq('event_id', eventId)
          .eq('status', 'approved')
          .order('approved_at', ascending: true),
      _db.from('orders').select('id').eq('event_id', eventId).eq('status', 'rejected').count(CountOption.exact),
      _db.from('print_batches').select('printing_cost_paisa').eq('event_id', eventId),
      _db.rpc<Object?>('ambassador_summary', params: {'p_event_id': eventId}).catchError((Object _) => null),
    ]);
    final orders = [for (final o in r[0] as List) ReportOrder.fromRow((o as Map).cast<String, dynamic>())];
    final rejected = (r[1] as PostgrestResponse).count;
    final printing = (r[2] as List).fold<int>(
      0,
      (s, b) => s + (((b as Map)['printing_cost_paisa'] as num?)?.toInt() ?? 0),
    );
    final amb = r[3] is List ? (r[3] as List).cast<Map<String, dynamic>>() : const <Map<String, dynamic>>[];
    return ReportData.from(orders, rejected: rejected, printingCostPaisa: printing, ambassadors: amb);
  }
}

final societyRepositoryProvider = Provider((ref) => SocietyRepository(ref.watch(supabaseClientProvider)));

Future<Org> _org(Ref ref, String slug) async {
  final org = await ref.watch(orgProvider(slug).future);
  if (org == null) throw const OrgNotAllowed();
  return org;
}

final societyTeamProvider = FutureProvider.autoDispose.family<SocietyTeam, String>((ref, slug) async {
  return ref.watch(societyRepositoryProvider).team(await _org(ref, slug));
});

final orgAllAccountsProvider = FutureProvider.autoDispose.family<({Org org, List<OrgAccountRow> accounts}), String>((
  ref,
  slug,
) async {
  final org = await _org(ref, slug);
  return (org: org, accounts: await ref.watch(societyRepositoryProvider).accounts(org.id));
});

final societyProfileProvider = FutureProvider.autoDispose.family<SocietyProfile, String>((ref, slug) async {
  return ref.watch(societyRepositoryProvider).profile(await _org(ref, slug));
});

final orgHistoryProvider = FutureProvider.autoDispose.family<HistoryPage, HistoryQuery>((ref, q) async {
  final org = await _org(ref, q.society);
  String? eventId;
  if (q.event != null) {
    final e = await ref.watch(orgEventProvider((society: q.society, event: q.event!)).future);
    eventId = e.event.id;
  }
  return ref.watch(societyRepositoryProvider).history(org, q, eventId: eventId);
});

final eventReportProvider = FutureProvider.autoDispose.family<ReportData, String>((ref, eventId) {
  return ref.watch(societyRepositoryProvider).report(eventId);
});
