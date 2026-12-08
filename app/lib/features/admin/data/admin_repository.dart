import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/organize/domain/org_decision.dart';

/// The admin home (design 114): overview numbers, what needs attention and
/// the events of today and tomorrow.
class AdminHome {
  const AdminHome({
    required this.overview,
    required this.failedEmails,
    required this.deletions,
    required this.soon,
    required this.recent,
  });
  final AdminOverview overview;
  final List<EmailLogEntry> failedEmails;
  final List<({String id, String? name, String? email, DateTime at})> deletions;
  final List<({AdminEventRow event, int tickets})> soon;
  final List<AuditEntry> recent;
}

class AdminApprovals {
  const AdminApprovals({required this.orgs, required this.events});
  final List<PendingOrg> orgs;
  final List<PendingEvent> events;
  int get total => orgs.length + events.length;
}

class AdminFraud {
  const AdminFraud({required this.disputes, required this.flags, required this.repeat});
  final List<AdminDispute> disputes;
  final List<DuplicateFlag> flags;
  final List<RepeatRejection> repeat;
}

class AdminUniversities {
  const AdminUniversities({required this.requests, required this.approved});
  final List<UniversityRequest> requests;
  final List<({String id, String label})> approved;
}

String universityLabel(Map<Object?, Object?>? u) {
  if (u == null) return 'University not listed';
  final name = u['name'] as String? ?? 'University';
  final city = u['city'] as String?;
  return city == null || city.isEmpty ? name : '$name, $city';
}

class AdminRepository {
  AdminRepository(this._db);
  final SupabaseClient _db;

  Future<Map<String, String>> _names(Iterable<String?> ids) async {
    final list = {...ids.whereType<String>()}.toList();
    if (list.isEmpty) return const {};
    final rows = await _db.from('profiles').select('id, full_name, email').inFilter('id', list);
    return {
      for (final r in rows) r['id'] as String: (r['full_name'] as String?) ?? (r['email'] as String?) ?? 'Unknown',
    };
  }

  Future<List<({String id, String label})>> _approvedUniversities() async {
    final rows = await _db.from('universities').select('id, name, city').eq('status', 'approved').order('name');
    return [for (final u in rows) (id: u['id'] as String, label: universityLabel(u))];
  }

  /// A private file (society proof, payment screenshot, student card) for 10
  /// minutes. Storage lets admins read these buckets; nothing is saved.
  Future<String?> signedUrl(String bucket, String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await _db.storage.from(bucket).createSignedUrl(path, 600);
    } on Object {
      return null;
    }
  }

  Future<AdminHome> home(DateTime now) async {
    // Today and tomorrow in Pakistan time (UTC+5, no daylight saving).
    final pkt = now.toUtc().add(const Duration(hours: 5));
    final dayStart = DateTime.utc(pkt.year, pkt.month, pkt.day).subtract(const Duration(hours: 5));
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('admin_overview'),
      _db
          .from('email_log')
          .select('id, to_email, template, error, status, created_at, related_id')
          .eq('status', 'failed')
          .order('created_at', ascending: false)
          .limit(5),
      _db
          .from('profiles')
          .select('id, full_name, email, deletion_requested_at')
          .not('deletion_requested_at', 'is', null)
          .order('deletion_requested_at')
          .limit(10),
      _db
          .from('events')
          .select('${AdminEventRow.select}, organizations!inner ( id, name, slug, deleted_at )')
          .eq('status', 'published')
          .gte('starts_at', dayStart.toIso8601String())
          .lt('starts_at', dayStart.add(const Duration(days: 2)).toIso8601String())
          .order('starts_at')
          .limit(12),
      _db
          .from('audit_log')
          .select('id, action, actor_id, target_type, target_id, created_at, details')
          .order('created_at', ascending: false)
          .limit(8),
    ]);
    final recent = rowsOf(r[4]);
    final names = await _names(recent.map((a) => a['actor_id'] as String?));
    return AdminHome(
      overview: AdminOverview.fromJson(r[0]),
      failedEmails: [for (final e in rowsOf(r[1])) EmailLogEntry.fromRow(e)],
      deletions: [
        for (final d in rowsOf(r[2]))
          (
            id: d['id'] as String,
            name: d['full_name'] as String?,
            email: d['email'] as String?,
            at: DateTime.parse(d['deletion_requested_at'] as String),
          ),
      ],
      soon: [
        for (final e in rowsOf(r[3])) (event: AdminEventRow.fromRow(e), tickets: countOf(e['tickets'])),
      ],
      recent: [for (final a in recent) AuditEntry.fromRow(a, names)],
    );
  }

  Future<AdminApprovals> approvals() async {
    final r = await Future.wait<Object?>([
      _db
          .from('organizations')
          .select(
            'id, slug, name, type, about, logo_url, social_links, proof_path, created_at, created_by, universities ( name, city, status )',
          )
          .eq('status', 'pending')
          .isFilter('deleted_at', null)
          .order('created_at'),
      _db
          .from('events')
          .select(
            'id, slug, name, venue, starts_at, ends_at, capacity, visibility, format, description, poster_url, submitted_at, '
            'organizations!inner ( slug, name, status ), ticket_types ( name, price_paisa, quantity, requires_student_card )',
          )
          .eq('status', 'pending_review')
          .order('submitted_at'),
    ]);
    final orgs = rowsOf(r[0]);
    final events = rowsOf(r[1]);
    final orgIds = [for (final o in orgs) o['id'] as String];
    final eventIds = [for (final e in events) e['id'] as String];
    final creatorIds = {for (final o in orgs) ?o['created_by'] as String?}.toList();
    final more = await Future.wait<Object?>([
      creatorIds.isEmpty
          ? Future.value(const [])
          : _db.from('profiles').select('id, full_name, email, phone').inFilter('id', creatorIds),
      orgIds.isEmpty
          ? Future.value(const [])
          : _db
                .from('organization_heads')
                .select('org_id, is_submitter, name, phone, email')
                .inFilter('org_id', orgIds),
      orgIds.isEmpty
          ? Future.value(const [])
          : _db
                .from('audit_log')
                .select('id, action, actor_id, target_id, details, created_at')
                .eq('target_type', 'organization')
                .inFilter('target_id', orgIds)
                .inFilter('action', historyActions(HistoryFilter.reviews, HistoryResult.all))
                .order('id'),
      eventIds.isEmpty
          ? Future.value(const [])
          : _db
                .from('audit_log')
                .select('id, action, actor_id, target_id, details, created_at')
                .eq('target_type', 'event')
                .inFilter('target_id', eventIds)
                .inFilter('action', historyActions(HistoryFilter.reviews, HistoryResult.all, forEvent: true))
                .order('id'),
    ]);
    final creators = {for (final c in rowsOf(more[0])) c['id'] as String: c};
    final heads = {for (final h in rowsOf(more[1])) h['org_id'] as String: h};
    final orgLog = rowsOf(more[2]);
    final eventLog = rowsOf(more[3]);
    final names = await _names([...orgLog, ...eventLog].map((l) => l['actor_id'] as String?));
    List<AuditEntry> historyOf(List<Json> log, String id) => requestHistory([
      for (final l in log)
        if (l['target_id'] == id) AuditEntry.fromRow(l, names),
    ]);

    return AdminApprovals(
      orgs: [
        for (final o in orgs)
          () {
            final c = creators[o['created_by']];
            final h = heads[o['id']];
            final uni = o['universities'] as Map?;
            final links = o['social_links'];
            return PendingOrg(
              id: o['id'] as String,
              slug: o['slug'] as String? ?? '',
              name: o['name'] as String? ?? 'Society',
              type: o['type'] as String? ?? 'society',
              createdAt: DateTime.parse(o['created_at'] as String),
              about: o['about'] as String?,
              links: links is Map
                  ? {
                      for (final e in links.entries)
                        if (e.value is String && (e.value as String).isNotEmpty) '${e.key}': e.value as String,
                    }
                  : const {},
              proofPath: o['proof_path'] as String?,
              university: uni == null ? null : universityLabel(uni),
              universityPending: uni?['status'] == 'pending',
              creator: c == null
                  ? null
                  : (name: c['full_name'] as String?, email: c['email'] as String?, phone: c['phone'] as String?),
              head: h == null
                  ? null
                  : (
                      name: h['name'] as String? ?? '',
                      phone: h['phone'] as String?,
                      email: h['email'] as String?,
                      isSubmitter: h['is_submitter'] == true,
                    ),
              history: historyOf(orgLog, o['id'] as String),
            );
          }(),
      ],
      events: [
        for (final e in events)
          () {
            final org = e['organizations'] as Map? ?? const {};
            return PendingEvent(
              id: e['id'] as String,
              slug: e['slug'] as String? ?? '',
              name: e['name'] as String? ?? 'Event',
              orgSlug: org['slug'] as String? ?? '',
              orgName: org['name'] as String? ?? 'Society',
              orgStatus: org['status'] as String? ?? 'approved',
              startsAt: DateTime.parse(e['starts_at'] as String),
              endsAt: DateTime.parse(e['ends_at'] as String),
              format: e['format'] as String? ?? 'single',
              visibility: e['visibility'] as String? ?? 'public',
              venue: e['venue'] as String?,
              capacity: (e['capacity'] as num?)?.toInt(),
              description: e['description'] as String?,
              submittedAt: dateOf(e['submitted_at']),
              ticketTypes: [
                for (final t in rowsOf(e['ticket_types']))
                  (
                    name: t['name'] as String? ?? 'Ticket',
                    pricePaisa: intOf(t['price_paisa']),
                    quantity: intOf(t['quantity']),
                    card: t['requires_student_card'] == true,
                  ),
              ],
              history: historyOf(eventLog, e['id'] as String),
            );
          }(),
      ],
    );
  }

  Future<List<AdminOrderRow>> searchOrders(String raw) async {
    final q = classifyOrderQuery(raw);
    if (q == null) return const [];
    var query = _db
        .from('orders')
        .select('id, ref_code, status, buyer_name, buyer_email, buyer_phone, total_paisa, created_at, events!inner ( name )');
    query = switch (q.kind) {
      OrderQueryKind.id => query.eq('id', q.value),
      OrderQueryKind.ref => query.ilike('ref_code', '%${q.value}%'),
      OrderQueryKind.email => query.ilike('buyer_email', '%${q.value}%'),
      OrderQueryKind.phone => query.ilike('buyer_phone', '%${q.value}%'),
      OrderQueryKind.name => query.ilike('buyer_name', '%${q.value}%'),
    };
    final rows = await query.order('created_at', ascending: false).limit(50);
    return [for (final r in rows) AdminOrderRow.fromRow(r)];
  }

  Future<AdminOrderDetail?> order(String id) async {
    final o = await _db
        .from('orders')
        .select(
          '*, events!inner ( id, name, slug, starts_at, status, org_id, organizations!inner ( id, name, slug ) ), '
          'order_items ( quantity, unit_price_paisa, ticket_types!inner ( name ) ), '
          'print_sellers ( name, ref_code ), promo_codes ( code )',
        )
        .eq('id', id)
        .maybeSingle();
    if (o == null) return null;
    final ev = o['events'] as Map;
    final org = ev['organizations'] as Map;
    final userId = o['user_id'] as String?;
    final r = await Future.wait<Object?>([
      _db
          .from('payment_proofs')
          .select('*, payment_accounts ( kind, bank_name, account_number )')
          .eq('order_id', id)
          .order('created_at', ascending: false),
      _db
          .from('tickets')
          .select('id, code, status, holder_name, checked_in_at, checkin_method, ticket_types!inner ( name )')
          .eq('order_id', id),
      _db
          .from('audit_log')
          .select('id, action, actor_id, details, created_at')
          .eq('target_type', 'order')
          .eq('target_id', id)
          .order('created_at'),
      _db.from('disputes').select().eq('order_id', id).order('created_at', ascending: false),
      userId == null
          ? Future.value(null)
          : _db.from('profiles').select('id, full_name, email, phone, is_suspended').eq('id', userId).maybeSingle(),
      _db.rpc<Object?>('org_team', params: {'p_org_id': org['id']}),
    ]);
    final proofs = rowsOf(r[0]);
    final tickets = rowsOf(r[1]);
    final ticketIds = [for (final t in tickets) t['id'] as String];
    final dupIds = {
      for (final p in proofs)
        for (final d in (p['duplicate_order_ids'] as List? ?? const [])) '$d',
    }.toList();
    final more = await Future.wait<Object?>([
      ticketIds.isEmpty
          ? Future.value(const [])
          : _db
                .from('checkins')
                .select('id, ticket_id, result, method, device, created_at')
                .inFilter('ticket_id', ticketIds)
                .order('created_at'),
      dupIds.isEmpty ? Future.value(const []) : _db.from('orders').select('id, ref_code').inFilter('id', dupIds),
    ]);
    final scans = rowsOf(more[0]);
    final dups = {for (final d in rowsOf(more[1])) d['id'] as String: d['ref_code'] as String? ?? ''};
    final audit = rowsOf(r[2]);
    final names = await _names(audit.map((a) => a['actor_id'] as String?));
    final buyer = r[4] as Map<String, dynamic>?;
    final seller = o['print_sellers'] as Map?;

    return AdminOrderDetail(
      row: AdminOrderRow.fromRow({...o, 'events': ev}),
      eventName: ev['name'] as String? ?? 'Event',
      eventSlug: ev['slug'] as String? ?? '',
      eventStatus: ev['status'] as String? ?? '',
      orgName: org['name'] as String? ?? 'Society',
      orgSlug: org['slug'] as String? ?? '',
      items: [
        for (final i in rowsOf(o['order_items'])) '${intOf(i['quantity'])}x ${(i['ticket_types'] as Map?)?['name'] ?? 'Ticket'}',
      ].join(', '),
      discountPaisa: intOf(o['discount_paisa']),
      promoCode: (o['promo_codes'] as Map?)?['code'] as String?,
      ambassador: seller == null
          ? null
          : '${seller['name']} (${seller['ref_code']}, ${o['referral_source'] as String? ?? 'link'})',
      submittedAt: dateOf(o['submitted_at']),
      decidedAt: dateOf(o['decided_at']),
      rejectReason: o['reject_reason'] as String?,
      refundedAt: dateOf(o['refunded_at']),
      refundNote: o['refund_note'] as String?,
      buyer: buyer == null
          ? null
          : (
              id: buyer['id'] as String,
              name: buyer['full_name'] as String?,
              email: buyer['email'] as String?,
              phone: buyer['phone'] as String?,
              suspended: buyer['is_suspended'] == true,
            ),
      organizers: [
        for (final t in rowsOf(r[5]))
          if (t['role'] != 'scanner')
            (
              name: (t['full_name'] as String?) ?? '-',
              role: t['role'] as String? ?? 'member',
              email: t['email'] as String?,
              phone: t['phone'] as String?,
            ),
      ],
      proofs: [
        for (final p in proofs)
          () {
            final acc = p['payment_accounts'] as Map?;
            final ids = [for (final d in (p['duplicate_order_ids'] as List? ?? const [])) '$d'];
            return AdminProof(
              id: p['id'] as String,
              status: p['status'] as String? ?? 'pending',
              createdAt: DateTime.parse(p['created_at'] as String),
              transactionId: p['transaction_id'] as String?,
              senderName: p['sender_name'] as String?,
              paidTo: acc == null
                  ? null
                  : '${accountKindLabel(acc['kind'] as String?, acc['bank_name'] as String?)} · ${acc['account_number'] ?? ''}',
              imageHash: p['image_hash'] as String?,
              rejectReason: p['reject_reason'] as String?,
              duplicate: p['is_possible_duplicate'] == true,
              duplicateReasons: [for (final x in (p['duplicate_reasons'] as List? ?? const [])) '$x'],
              duplicateOrders: [
                for (final d in ids)
                  if (dups[d] != null) (id: d, ref: dups[d]!),
              ],
              screenshotPath: p['screenshot_path'] as String?,
              cardPath: p['student_card_path'] as String?,
            );
          }(),
      ],
      tickets: [
        for (final t in tickets)
          AdminTicket(
            id: t['id'] as String,
            code: t['code'] as String? ?? '',
            status: t['status'] as String? ?? 'valid',
            typeName: (t['ticket_types'] as Map?)?['name'] as String? ?? 'Ticket',
            holder: t['holder_name'] as String?,
            scans: [
              for (final s in scans)
                if (s['ticket_id'] == t['id'])
                  (
                    at: DateTime.parse(s['created_at'] as String),
                    method: s['method'] as String? ?? '',
                    result: s['result'] as String? ?? '',
                    device: s['device'] as String?,
                  ),
            ],
          ),
      ],
      audit: [for (final a in audit) AuditEntry.fromRow(a, names)],
      disputes: [for (final d in rowsOf(r[3])) AdminDispute.fromRow(d)],
    );
  }

  Future<AdminFraud> fraud() async {
    final r = await Future.wait<Object?>([
      _db
          .from('disputes')
          .select(
            'id, message, status, created_at, orders!inner ( id, ref_code, status, buyer_name, total_paisa, events!inner ( name ) )',
          )
          .eq('status', 'open')
          .order('created_at'),
      _db
          .from('payment_proofs')
          .select(
            'id, created_at, status, transaction_id, duplicate_reasons, duplicate_order_ids, user_id, '
            'orders!inner ( id, ref_code, total_paisa, status, buyer_name, created_at, events!inner ( name, organizations!inner ( name ) ) )',
          )
          .eq('is_possible_duplicate', true)
          .order('created_at', ascending: false)
          .limit(100),
      _db.rpc<Object?>('admin_repeat_rejections', params: {'p_min': 3}),
    ]);
    final flags = rowsOf(r[1]);
    final userIds = {for (final f in flags) ?f['user_id'] as String?}.toList();
    final users = userIds.isEmpty
        ? const <Json>[]
        : await _db.from('profiles').select('id, email, is_suspended').inFilter('id', userIds);
    final userMap = {for (final u in users) u['id'] as String: u};
    return AdminFraud(
      disputes: [for (final d in rowsOf(r[0])) AdminDispute.fromRow(d)],
      flags: [
        for (final f in flags)
          () {
            final o = (f['orders'] as Map).cast<String, dynamic>();
            final ev = o['events'] as Map?;
            final u = userMap[f['user_id']];
            return DuplicateFlag(
              id: f['id'] as String,
              createdAt: DateTime.parse(f['created_at'] as String),
              reasons: [for (final x in (f['duplicate_reasons'] as List? ?? const [])) '$x'],
              transactionId: f['transaction_id'] as String?,
              order: AdminOrderRow.fromRow(o),
              orgName: (ev?['organizations'] as Map?)?['name'] as String?,
              userId: u?['id'] as String?,
              userEmail: u?['email'] as String?,
              userSuspended: u?['is_suspended'] == true,
            );
          }(),
      ],
      repeat: [for (final x in rowsOf(r[2])) RepeatRejection.fromRow(x)],
    );
  }

  Future<List<AdminUserRow>> users(String raw, AdminUserFilter filter) async {
    final q = raw.trim().replaceAll(RegExp('[%,()]'), '');
    var query = _db
        .from('profiles')
        .select(
          'id, full_name, email, phone, is_admin, is_suspended, suspended_reason, deletion_requested_at, deleted_at, '
          'created_at, organization_members(role, organizations(name))',
        );
    if (q.isNotEmpty) {
      if (q.contains('@')) {
        query = query.ilike('email', '%${q.toLowerCase()}%');
      } else if (RegExp(r'^[+\d\s-]{6,}$').hasMatch(q)) {
        final d = q.replaceAll(RegExp(r'\D'), '');
        query = query.ilike('phone', '%${d.length > 10 ? d.substring(d.length - 10) : d}%');
      } else {
        query = query.ilike('full_name', '%$q%');
      }
    }
    query = switch (filter) {
      AdminUserFilter.suspended => query.eq('is_suspended', true).isFilter('deleted_at', null),
      AdminUserFilter.deletion => query.not('deletion_requested_at', 'is', null),
      AdminUserFilter.deleted => query.not('deleted_at', 'is', null),
      AdminUserFilter.all => query,
    };
    final rows = await query.order('created_at', ascending: false).limit(50);
    return [for (final r in rows) AdminUserRow.fromRow(r)];
  }

  Future<AdminUserDetail?> user(String id) async {
    final r = await Future.wait<Object?>([
      _db
          .from('profiles')
          .select(
            'id, full_name, email, phone, university_id, is_admin, is_suspended, suspended_reason, deletion_requested_at, deleted_at, created_at',
          )
          .eq('id', id)
          .maybeSingle(),
      _db
          .from('organization_members')
          .select('org_id, role, created_at, organizations(name, slug, status, deleted_at)')
          .eq('user_id', id),
      _db
          .from('organizations')
          .select('id, name')
          .inFilter('status', ['approved', 'pending'])
          .isFilter('deleted_at', null)
          .order('name'),
      _db
          .from('orders')
          .select('id, ref_code, status, total_paisa, ticket_count, created_at, refunded_at, events ( name )')
          .eq('user_id', id)
          .order('created_at', ascending: false)
          .limit(20),
      _db.from('tickets').select('id').eq('owner_id', id).count(CountOption.exact),
      _approvedUniversities(),
      _db.from('payment_proofs').select('id').eq('user_id', id).count(CountOption.exact),
      _db.from('disputes').select('id').eq('user_id', id).count(CountOption.exact),
      _db.from('organizations').select('id').eq('created_by', id).count(CountOption.exact),
    ]);
    final p = r[0] as Map<String, dynamic>?;
    if (p == null) return null;
    final memberships = rowsOf(r[1]);
    final orders = [for (final o in rowsOf(r[3])) AdminOrderRow.fromRow(o)];
    int n(Object? x) => (x as PostgrestResponse?)?.count ?? 0;
    final tickets = n(r[4]);
    final memberOf = {for (final m in memberships) m['org_id'] as String};
    return AdminUserDetail(
      user: AdminUserRow.fromRow(p),
      universityId: p['university_id'] as String?,
      isMe: _db.auth.currentUser?.id == id,
      memberships: [
        for (final m in memberships)
          () {
            final o = m['organizations'] as Map?;
            return (
              orgId: m['org_id'] as String,
              orgName: o?['name'] as String? ?? 'Society',
              orgSlug: o?['slug'] as String?,
              orgStatus: o?['status'] as String?,
              orgDeleted: o?['deleted_at'] != null,
              role: m['role'] as String? ?? 'member',
              since: dateOf(m['created_at']),
            );
          }(),
      ],
      orders: orders,
      ticketCount: tickets,
      hasRecords: orders.isNotEmpty || tickets > 0 || n(r[6]) > 0 || n(r[7]) > 0 || n(r[8]) > 0,
      universities: r[5]! as List<({String id, String label})>,
      orgsToAdd: [
        for (final o in rowsOf(r[2]))
          if (!memberOf.contains(o['id'])) (id: o['id'] as String, name: o['name'] as String? ?? 'Society'),
      ],
    );
  }

  Future<List<AdminSocietyRow>> societies(String raw, AdminSocietyFilter filter) async {
    final q = raw.trim().replaceAll(RegExp('[%,()]'), '');
    var query = _db
        .from('organizations')
        .select(
          'id, name, slug, status, type, created_at, deleted_at, suspended_reason, universities ( short_name, name ), '
          'organization_members ( role, profiles ( full_name, email ) ), events ( id )',
        );
    if (q.isNotEmpty) query = query.or('name.ilike.%$q%,slug.ilike.%${q.toLowerCase()}%');
    if (filter == AdminSocietyFilter.deleted) {
      query = query.not('deleted_at', 'is', null);
    } else {
      query = query.isFilter('deleted_at', null);
      if (filter.key.isNotEmpty) query = query.eq('status', filter.key);
    }
    final rows = await query.order('created_at', ascending: false).limit(100);
    return [for (final r in rows) AdminSocietyRow.fromRow(r)];
  }

  Future<AdminSocietyDetail?> society(String id) async {
    final r = await Future.wait<Object?>([
      _db.from('organizations').select('*, universities ( name, city )').eq('id', id).maybeSingle(),
      _db
          .from('organization_members')
          .select('user_id, role, created_at, profiles ( full_name, email, phone, is_suspended )')
          .eq('org_id', id),
      _db.from('events').select(AdminEventRow.select).eq('org_id', id).order('starts_at', ascending: false),
      _db
          .from('payment_accounts')
          .select('id, kind, bank_name, account_title, account_number, is_active')
          .eq('org_id', id)
          .order('created_at'),
      _approvedUniversities(),
      _db
          .from('audit_log')
          .select('id, action, actor_id, details, created_at')
          .eq('target_type', 'organization')
          .eq('target_id', id)
          .order('id', ascending: false)
          .limit(40),
    ]);
    final o = r[0] as Map<String, dynamic>?;
    if (o == null) return null;
    final log = rowsOf(r[5]);
    final names = await _names(log.map((l) => l['actor_id'] as String?));
    const order = ['owner', 'member', 'scanner'];
    final members = [
      for (final m in rowsOf(r[1]))
        (
          userId: m['user_id'] as String,
          name: (m['profiles'] as Map?)?['full_name'] as String?,
          email: (m['profiles'] as Map?)?['email'] as String?,
          phone: (m['profiles'] as Map?)?['phone'] as String?,
          suspended: (m['profiles'] as Map?)?['is_suspended'] == true,
          role: m['role'] as String? ?? 'member',
        ),
    ]..sort((a, b) => order.indexOf(a.role).compareTo(order.indexOf(b.role)));
    final orgJson = {'id': o['id'], 'name': o['name'], 'slug': o['slug'], 'deleted_at': o['deleted_at']};
    return AdminSocietyDetail(
      id: o['id'] as String,
      name: o['name'] as String? ?? 'Society',
      slug: o['slug'] as String? ?? '',
      status: o['status'] as String? ?? 'pending',
      type: o['type'] as String? ?? 'society',
      createdAt: DateTime.parse(o['created_at'] as String),
      universityId: o['university_id'] as String?,
      university: o['universities'] == null ? null : universityLabel(o['universities'] as Map),
      deletedAt: dateOf(o['deleted_at']),
      deletedReason: o['deleted_reason'] as String?,
      suspendedAt: dateOf(o['suspended_at']),
      suspendedReason: o['suspended_reason'] as String?,
      members: members,
      events: [for (final e in rowsOf(r[2])) AdminEventRow.fromRow(e, org: orgJson)],
      accounts: [
        for (final a in rowsOf(r[3]))
          (
            id: a['id'] as String,
            label: accountKindLabel(a['kind'] as String?, a['bank_name'] as String?),
            title: a['account_title'] as String?,
            number: a['account_number'] as String?,
            active: a['is_active'] == true,
          ),
      ],
      log: [for (final l in log) AuditEntry.fromRow(l, names)],
      universities: r[4]! as List<({String id, String label})>,
    );
  }

  Future<List<AdminEventRow>> events(String raw, AdminEventFilter filter, DateTime now) async {
    final q = raw.trim().replaceAll(RegExp('[%,()]'), '');
    final nowIso = now.toUtc().toIso8601String();
    var query = _db
        .from('events')
        .select('${AdminEventRow.select}, organizations!inner ( id, name, slug, status, deleted_at )');
    if (q.isNotEmpty) query = query.ilike('name', '%$q%');
    final ordered = switch (filter) {
      AdminEventFilter.upcoming => query.eq('status', 'published').gt('ends_at', nowIso).order('starts_at'),
      AdminEventFilter.paused =>
        query.not('sales_paused_at', 'is', null).eq('status', 'published').gt('ends_at', nowIso).order('starts_at'),
      AdminEventFilter.past =>
        query.eq('status', 'published').lte('ends_at', nowIso).order('starts_at', ascending: false),
      AdminEventFilter.all => query.order('starts_at', ascending: false),
      AdminEventFilter.pendingReview => query.eq('status', 'pending_review').order('starts_at', ascending: false),
      AdminEventFilter.draft => query.eq('status', 'draft').order('starts_at', ascending: false),
      AdminEventFilter.cancelled => query.eq('status', 'cancelled').order('starts_at', ascending: false),
    };
    final rows = await ordered.limit(100);
    return [for (final r in rows) AdminEventRow.fromRow(r)];
  }

  Future<SiteSettings> settings() async {
    final s = await _db.from('site_settings').select().eq('id', 1).maybeSingle();
    if (s == null) return const SiteSettings();
    final by = s['updated_by'] as String?;
    final names = await _names([by]);
    return SiteSettings(
      announcement: s['announcement'] as String? ?? '',
      tone: s['announcement_tone'] == 'warning' ? 'warning' : 'info',
      active: s['announcement_active'] == true,
      updatedAt: dateOf(s['updated_at']),
      updatedBy: by == null ? null : names[by],
      appMinBuild: (s['app_min_build'] as num?)?.toInt(),
      appMaintenance: s['app_maintenance'] as String?,
    );
  }

  /// D-142: the app's minimum build and maintenance message (is_admin checked
  /// in the database function, which also writes the audit log).
  Future<void> saveAppGate({int? minBuild, String? maintenance}) =>
      _db.rpc<void>('admin_save_app_gate', params: {'p_min_build': minBuild, 'p_maintenance': maintenance});

  Future<AdminUniversities> universities() async {
    final all = await _db
        .from('universities')
        .select(
          'id, name, short_name, city, email_domain, status, created_at, requester:profiles!universities_requested_by_fkey ( full_name, email )',
        )
        .order('name');
    final requests = [for (final u in all) if (u['status'] == 'pending') u]
      ..sort((a, b) => (a['created_at'] as String).compareTo(b['created_at'] as String));
    final ids = [for (final u in requests) u['id'] as String];
    final counts = ids.isEmpty
        ? const <Object?>[<Json>[], <Json>[]]
        : await Future.wait<Object?>([
            _db.from('profiles').select('university_id').inFilter('university_id', ids),
            _db.from('organizations').select('university_id').inFilter('university_id', ids),
          ]);
    Map<String, int> countBy(Object? rows) {
      final m = <String, int>{};
      for (final r in rowsOf(rows)) {
        final k = r['university_id'] as String?;
        if (k != null) m[k] = (m[k] ?? 0) + 1;
      }
      return m;
    }

    final students = countBy(counts[0]);
    final societies = countBy(counts[1]);
    return AdminUniversities(
      requests: [
        for (final u in requests)
          UniversityRequest(
            id: u['id'] as String,
            name: u['name'] as String? ?? '',
            createdAt: DateTime.parse(u['created_at'] as String),
            shortName: u['short_name'] as String?,
            city: u['city'] as String?,
            emailDomain: u['email_domain'] as String?,
            requester: (u['requester'] as Map?)?['full_name'] as String? ?? (u['requester'] as Map?)?['email'] as String?,
            students: students[u['id']] ?? 0,
            societies: societies[u['id']] ?? 0,
          ),
      ],
      approved: [
        for (final u in all)
          if (u['status'] == 'approved') (id: u['id'] as String, label: universityLabel(u)),
      ],
    );
  }

  Future<List<CampusAmbassador>> campusAmbassadors() async {
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('campus_ambassador_stats', params: {'p_user_id': null}),
      _db.from('campus_ambassadors').select('user_id, university_id'),
    ]);
    final uni = {for (final c in rowsOf(r[1])) c['user_id'] as String: c['university_id'] as String?};
    return [
      for (final x in rowsOf(r[0])) CampusAmbassador.fromRow(x, universityId: uni[x['user_id']]),
    ];
  }

  Future<List<AuditEntry>> decisions(DecisionsFilter filter) async {
    final rows = await _db
        .from('audit_log')
        .select('id, action, actor_id, target_type, target_id, details, created_at')
        .inFilter('action', filter.list)
        .order('id', ascending: false)
        .limit(60);
    final names = await _names(rows.map((a) => a['actor_id'] as String?));
    return [for (final a in rows) AuditEntry.fromRow(a, names)];
  }

  Future<List<EmailLogEntry>> emails({required bool failedOnly}) async {
    var q = _db.from('email_log').select();
    if (failedOnly) q = q.eq('status', 'failed');
    final rows = await q.order('created_at', ascending: false).limit(100);
    return [for (final e in rows) EmailLogEntry.fromRow(e)];
  }
}

final adminRepositoryProvider = Provider((ref) => AdminRepository(ref.watch(supabaseClientProvider)));

final adminHomeProvider = FutureProvider.autoDispose<AdminHome>(
  (ref) => ref.watch(adminRepositoryProvider).home(DateTime.now()),
);
final adminApprovalsProvider = FutureProvider.autoDispose<AdminApprovals>(
  (ref) => ref.watch(adminRepositoryProvider).approvals(),
);
final adminOrderSearchProvider = FutureProvider.autoDispose.family<List<AdminOrderRow>, String>(
  (ref, q) => ref.watch(adminRepositoryProvider).searchOrders(q),
);
final adminOrderProvider = FutureProvider.autoDispose.family<AdminOrderDetail?, String>(
  (ref, id) => ref.watch(adminRepositoryProvider).order(id),
);
final adminFraudProvider = FutureProvider.autoDispose<AdminFraud>((ref) => ref.watch(adminRepositoryProvider).fraud());
final adminUsersProvider = FutureProvider.autoDispose.family<List<AdminUserRow>, (String, AdminUserFilter)>(
  (ref, k) => ref.watch(adminRepositoryProvider).users(k.$1, k.$2),
);
final adminUserProvider = FutureProvider.autoDispose.family<AdminUserDetail?, String>(
  (ref, id) => ref.watch(adminRepositoryProvider).user(id),
);
final adminSocietiesProvider = FutureProvider.autoDispose.family<List<AdminSocietyRow>, (String, AdminSocietyFilter)>(
  (ref, k) => ref.watch(adminRepositoryProvider).societies(k.$1, k.$2),
);
final adminSocietyProvider = FutureProvider.autoDispose.family<AdminSocietyDetail?, String>(
  (ref, id) => ref.watch(adminRepositoryProvider).society(id),
);
final adminEventsProvider = FutureProvider.autoDispose.family<List<AdminEventRow>, (String, AdminEventFilter)>(
  (ref, k) => ref.watch(adminRepositoryProvider).events(k.$1, k.$2, DateTime.now()),
);
final adminSettingsProvider = FutureProvider.autoDispose<SiteSettings>(
  (ref) => ref.watch(adminRepositoryProvider).settings(),
);
final adminUniversitiesProvider = FutureProvider.autoDispose<AdminUniversities>(
  (ref) => ref.watch(adminRepositoryProvider).universities(),
);
final adminCampusProvider = FutureProvider.autoDispose<List<CampusAmbassador>>(
  (ref) => ref.watch(adminRepositoryProvider).campusAmbassadors(),
);
final adminDecisionsProvider = FutureProvider.autoDispose.family<List<AuditEntry>, DecisionsFilter>(
  (ref, f) => ref.watch(adminRepositoryProvider).decisions(f),
);
final adminEmailsProvider = FutureProvider.autoDispose.family<List<EmailLogEntry>, bool>(
  (ref, failedOnly) => ref.watch(adminRepositoryProvider).emails(failedOnly: failedOnly),
);
