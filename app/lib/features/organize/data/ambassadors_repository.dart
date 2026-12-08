import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';

typedef TicketTypeName = ({String id, String name});

/// Everything the ambassador screens show for one event (the same reads as
/// the website's Ambassadors page, getAmbassadorPage).
class AmbassadorData {
  const AmbassadorData({
    required this.org,
    required this.event,
    required this.rows,
    required this.settings,
    required this.promos,
    required this.payouts,
    required this.applications,
    required this.team,
    required this.ticketTypes,
  });

  final Org org;
  final OrgEvent event;
  final List<AmbassadorRow> rows;
  final ReferralSettings settings;
  final List<PromoRow> promos;
  final List<Payout> payouts;
  final List<AmbassadorApplication> applications;
  final List<TeamPerson> team;
  final List<TicketTypeName> ticketTypes;

  List<AmbassadorApplication> get pendingApps => applications.where((a) => a.pending).toList();
  AmbassadorTotals get totals => ambassadorTotals(rows);

  /// A cancelled event is read only (as on the website).
  bool get editable => event.status != 'cancelled';

  String nameOf(String sellerId) => rows.where((r) => r.sellerId == sellerId).firstOrNull?.name ?? 'Ambassador';
  String typeName(String id) => ticketTypes.where((t) => t.id == id).firstOrNull?.name ?? '?';
}

class AmbassadorsRepository {
  AmbassadorsRepository(this._db);
  final SupabaseClient _db;

  Future<AmbassadorData> load(Org org, OrgEvent event) async {
    final id = event.id;
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('ambassador_summary', params: {'p_event_id': id}),
      _db.from('referral_settings').select().eq('event_id', id).maybeSingle(),
      _db.from('promo_codes').select().eq('event_id', id).order('created_at'),
      _db
          .from('orders')
          .select('promo_code_id, status, hold_expires_at, discount_paisa')
          .eq('event_id', id)
          .not('promo_code_id', 'is', null),
      _db
          .from('referral_payouts')
          .select('id, seller_id, amount_paisa, note, created_at')
          .eq('event_id', id)
          .order('created_at', ascending: false),
      _db.rpc<Object?>('ambassador_applications_for', params: {'p_event_id': id}),
      _db.rpc<Object?>('org_team', params: {'p_org_id': org.id}),
      _db.from('ticket_types').select('id, name').eq('event_id', id).order('sort_order'),
    ]);
    List<Map<String, dynamic>> rows(Object? x) => [
      for (final e in (x as List? ?? const [])) (e as Map).cast<String, dynamic>(),
    ];

    // Promo use: held (not expired), in review or approved; discount on approved.
    final now = DateTime.now();
    final usage = <String, ({int uses, int approved, int discount})>{};
    for (final o in rows(r[3])) {
      final pid = o['promo_code_id'] as String?;
      if (pid == null) continue;
      final u = usage[pid] ?? (uses: 0, approved: 0, discount: 0);
      final hold = o['hold_expires_at'] is String ? DateTime.parse(o['hold_expires_at'] as String) : null;
      final status = o['status'];
      final live =
          status == 'approved' ||
          status == 'under_review' ||
          (status == 'awaiting_payment' && hold != null && hold.isAfter(now));
      final approved = status == 'approved';
      usage[pid] = (
        uses: u.uses + (live ? 1 : 0),
        approved: u.approved + (approved ? 1 : 0),
        discount: u.discount + (approved ? ((o['discount_paisa'] as num?)?.toInt() ?? 0) : 0),
      );
    }

    return AmbassadorData(
      org: org,
      event: event,
      rows: [for (final x in rows(r[0])) AmbassadorRow.fromRow(x)],
      settings: ReferralSettings.fromRow(r[1] as Map<String, dynamic>?),
      promos: [
        for (final p in rows(r[2]))
          PromoRow.fromRow(
            p,
            uses: usage[p['id']]?.uses ?? 0,
            approved: usage[p['id']]?.approved ?? 0,
            discountPaisa: usage[p['id']]?.discount ?? 0,
          ),
      ],
      payouts: [for (final p in rows(r[4])) Payout.fromRow(p)],
      applications: [for (final a in rows(r[5])) AmbassadorApplication.fromRow(a)],
      team: [for (final t in rows(r[6])) TeamPerson.fromRow(t)],
      ticketTypes: [for (final t in rows(r[7])) (id: t['id'] as String, name: t['name'] as String? ?? 'Ticket')],
    );
  }
}

final ambassadorsRepositoryProvider = Provider((ref) => AmbassadorsRepository(ref.watch(supabaseClientProvider)));

final ambassadorDataProvider = FutureProvider.autoDispose.family<AmbassadorData, EventKey>((ref, k) async {
  final e = await ref.watch(orgEventProvider(k).future);
  return ref.watch(ambassadorsRepositoryProvider).load(e.org, e.event);
});
