import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';

/// Numbers for "At a glance": live events and those that ended in the last 7 days.
class Glance {
  const Glance({
    this.onlinePaisa = 0,
    this.paperCashPaisa = 0,
    this.sold = 0,
    this.live = 0,
    this.drafts = 0,
    this.pending = 0,
  });
  final int onlinePaisa;
  final int paperCashPaisa;
  final int sold;
  final int live;
  final int drafts;
  final int pending;
  int get collectedPaisa => onlinePaisa + paperCashPaisa;
}

class OrgHome {
  const OrgHome({required this.org, required this.events, required this.glance});
  final Org org;
  final List<OrgEvent> events;
  final Glance glance;

  /// Has the society ever had a live (or cancelled) event? Before that the
  /// home shows "How TickLO works" instead of numbers.
  bool get everLive => events.any((e) => e.status == 'published' || e.status == 'cancelled');
  int get pendingTotal => events.fold(0, (a, e) => a + e.pending);
}

/// An invite to join a society team (sent by email; also shown in the app).
class TeamInvite {
  const TeamInvite({
    required this.id,
    required this.token,
    required this.role,
    required this.orgName,
    required this.expiresAt,
    this.orgLogo,
    this.createdAt,
  });
  final String id;
  final String token;
  final String role;
  final String orgName;
  final String? orgLogo;
  final DateTime expiresAt;
  final DateTime? createdAt;

  String get roleLabel => role == 'member' ? 'Member' : 'Gate volunteer';
}

/// One invite link (`/invite/<token>`, D-143), as get_invite shows it: who it
/// is for and whether it can still be accepted.
class InviteLink {
  const InviteLink({
    required this.orgName,
    required this.orgSlug,
    required this.email,
    required this.role,
    required this.state,
    this.orgLogo,
  });

  factory InviteLink.fromJson(Map<String, dynamic> j) => InviteLink(
    orgName: j['org_name'] as String? ?? 'A society',
    orgSlug: j['org_slug'] as String? ?? '',
    email: j['email'] as String? ?? '',
    role: j['role'] as String? ?? 'scanner',
    state: j['state'] as String? ?? 'expired',
    orgLogo: j['org_logo_url'] as String?,
  );

  final String orgName;
  final String orgSlug;
  final String email;
  final String role;

  /// open, accepted, revoked or expired.
  final String state;
  final String? orgLogo;

  bool get isOpen => state == 'open';
  String get roleLabel => role == 'member' ? 'a team member' : 'a gate volunteer';
  bool isFor(String? myEmail) => myEmail != null && myEmail.toLowerCase() == email.toLowerCase();
}

/// An owner hand-over waiting for me (accept within 7 days, D-093).
class OwnerTransferRequest {
  const OwnerTransferRequest({
    required this.id,
    required this.orgSlug,
    required this.orgName,
    required this.expiresAt,
    this.orgLogo,
  });
  final String id;
  final String orgSlug;
  final String orgName;
  final String? orgLogo;
  final DateTime expiresAt;
}

/// D-133: what the Organize screens read. Reads go straight to Supabase as the
/// user (Row Level Security decides what a role may see, as on the website);
/// every change goes through OrgActions.
class OrganizeRepository {
  OrganizeRepository(this._db);
  final SupabaseClient _db;

  /// Societies I run (owner or member), owners first.
  Future<List<Org>> myOrgs() async {
    final rows = await _db.rpc<List<dynamic>>('my_org_memberships');
    final roles = <String, String>{
      for (final r in rows.cast<Map<String, dynamic>>())
        if (r['role'] != 'scanner') r['org_id'] as String: r['role'] as String,
    };
    if (roles.isEmpty) return const [];
    final orgs = await _db.from('organizations').select(Org.select).inFilter('id', roles.keys.toList());
    final list = [for (final o in orgs) Org.fromRow(o, role: roles[o['id']]!)];
    list.sort((a, b) {
      final byRole = (a.isOwner ? 0 : 1).compareTo(b.isOwner ? 0 : 1);
      return byRole != 0 ? byRole : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return list;
  }

  /// A society by its slug, for a TickLO admin who is not on its team (acts as owner, D-084).
  Future<Org?> orgForAdmin(String slug) async {
    final row = await _db
        .from('organizations')
        .select(Org.select)
        .eq('slug', slug)
        .isFilter('deleted_at', null)
        .maybeSingle();
    return row == null ? null : Org.fromRow(row, role: 'owner');
  }

  Future<OrgHome> home(Org org) async {
    final events = await _db
        .from('events')
        .select(OrgEvent.select)
        .eq('org_id', org.id)
        .order('starts_at', ascending: false);
    final ids = [for (final e in events) e['id'] as String];
    if (ids.isEmpty) return OrgHome(org: org, events: const [], glance: const Glance());

    final results = await Future.wait<List<dynamic>>([
      _db.from('orders').select('event_id').inFilter('event_id', ids).eq('status', 'under_review'),
      _db.from('tickets').select('event_id').inFilter('event_id', ids).inFilter('status', ['valid', 'checked_in']),
      _db.from('event_sessions').select('event_id, kind').inFilter('event_id', ids),
      _db.from('ticket_types').select('event_id, price_paisa').inFilter('event_id', ids),
      _db
          .from('event_payment_accounts')
          .select('event_id, payment_accounts!inner ( is_active )')
          .inFilter('event_id', ids)
          .eq('payment_accounts.is_active', true),
    ]);
    int countOf(List<dynamic> rows, String id) => rows.where((r) => (r as Map)['event_id'] == id).length;

    final list = <OrgEvent>[];
    for (final e in events) {
      final id = e['id'] as String;
      final sessions = results[2].where((r) => (r as Map)['event_id'] == id).toList();
      final types = results[3].where((r) => (r as Map)['event_id'] == id).toList();
      list.add(
        OrgEvent.fromRow(
          e,
          pending: countOf(results[0], id),
          sold: countOf(results[1], id),
          setup: SetupCounts(
            sessions: sessions.length,
            competitions: sessions.where((s) => (s as Map)['kind'] == 'competition').length,
            tickets: types.length,
            paidTickets: types.where((t) => ((t as Map)['price_paisa'] as num) > 0).length,
            accounts: countOf(results[4], id),
          ),
        ),
      );
    }

    final now = DateTime.now();
    final glanceEvents = list
        .where((e) => e.status == 'published' && e.endsAt.isAfter(now.subtract(const Duration(days: 7))))
        .take(8)
        .toList();
    final stats = await Future.wait(
      glanceEvents.map(
        (e) => _db.rpc<Object?>('event_stats', params: {'p_event_id': e.id}).catchError((Object _) => null),
      ),
    );
    var online = 0, cash = 0, sold = 0;
    for (final s in stats) {
      if (s is! Map) continue;
      online += (s['collected_paisa'] as num?)?.toInt() ?? 0;
      cash += (s['printed_cash_paisa'] as num?)?.toInt() ?? 0;
      final onlineTickets = s['online_tickets'] as num?;
      sold += onlineTickets != null
          ? onlineTickets.toInt() + ((s['printed_sold'] as num?)?.toInt() ?? 0)
          : (s['total_tickets'] as num?)?.toInt() ?? 0;
    }
    return OrgHome(
      org: org,
      events: list,
      glance: Glance(
        onlinePaisa: online,
        paperCashPaisa: cash,
        sold: sold,
        live: list.where((e) => e.isLive && e.endsAt.isAfter(now)).length,
        drafts: list.where((e) => e.isDraft).length,
        pending: list.fold(0, (a, e) => a + e.pending),
      ),
    );
  }

  /// Open invites sent to my email (RLS shows only those).
  Future<List<TeamInvite>> myInvites() async {
    final rows = await _db
        .from('org_invites')
        .select('id, token, role, expires_at, created_at, organizations ( name, logo_url )')
        .isFilter('accepted_at', null)
        .isFilter('revoked_at', null)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false);
    return [
      for (final r in rows)
        TeamInvite(
          id: r['id'] as String,
          token: r['token'] as String,
          role: r['role'] as String,
          orgName: (r['organizations'] as Map?)?['name'] as String? ?? 'A society',
          orgLogo: (r['organizations'] as Map?)?['logo_url'] as String?,
          expiresAt: DateTime.parse(r['expires_at'] as String),
          createdAt: r['created_at'] is String ? DateTime.parse(r['created_at'] as String) : null,
        ),
    ];
  }

  /// The invite behind a link, or null when the token is unknown (same RPC as
  /// the website's /invite page).
  Future<InviteLink?> inviteLink(String token) async {
    final data = await _db.rpc<dynamic>('get_invite', params: {'p_token': token});
    return data is Map<String, dynamic> ? InviteLink.fromJson(data) : null;
  }

  /// Owner hand-overs waiting for me.
  Future<List<OwnerTransferRequest>> myTransfers(String userId) async {
    final rows = await _db
        .from('org_owner_transfers')
        .select('id, expires_at, organizations ( slug, name, logo_url )')
        .eq('to_user', userId)
        .isFilter('accepted_at', null)
        .isFilter('declined_at', null)
        .isFilter('cancelled_at', null)
        .gt('expires_at', DateTime.now().toUtc().toIso8601String());
    return [
      for (final r in rows)
        if (r['organizations'] is Map)
          OwnerTransferRequest(
            id: r['id'] as String,
            orgSlug: (r['organizations'] as Map)['slug'] as String,
            orgName: (r['organizations'] as Map)['name'] as String,
            orgLogo: (r['organizations'] as Map)['logo_url'] as String?,
            expiresAt: DateTime.parse(r['expires_at'] as String),
          ),
    ];
  }
}

final organizeRepositoryProvider = Provider((ref) => OrganizeRepository(ref.watch(supabaseClientProvider)));

/// Societies I run. Empty when logged out or only a gate volunteer.
final myOrgsProvider = FutureProvider.autoDispose<List<Org>>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return const [];
  return ref.watch(organizeRepositoryProvider).myOrgs();
});

/// A society I can work in, by slug: from my teams, or any society for a TickLO admin.
final orgProvider = FutureProvider.autoDispose.family<Org?, String>((ref, slug) async {
  final mine = await ref.watch(myOrgsProvider.future);
  for (final o in mine) {
    if (o.slug == slug) return o;
  }
  final profile = await ref.watch(profileProvider.future);
  if (profile?.isAdmin ?? false) return ref.watch(organizeRepositoryProvider).orgForAdmin(slug);
  return null;
});

final orgHomeProvider = FutureProvider.autoDispose.family<OrgHome, String>((ref, slug) async {
  final org = await ref.watch(orgProvider(slug).future);
  if (org == null) throw const OrgNotAllowed();
  return ref.watch(organizeRepositoryProvider).home(org);
});

final myInvitesProvider = FutureProvider.autoDispose<List<TeamInvite>>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return const [];
  return ref.watch(organizeRepositoryProvider).myInvites();
});

/// The invite behind `/invite/<token>` (D-143). Read again when the login changes.
final inviteLinkProvider = FutureProvider.autoDispose.family<InviteLink?, String>((ref, token) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(organizeRepositoryProvider).inviteLink(token);
});

final myTransfersProvider = FutureProvider.autoDispose<List<OwnerTransferRequest>>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return const [];
  return ref.watch(organizeRepositoryProvider).myTransfers(userId);
});

/// The society or event is not one this person may open.
class OrgNotAllowed implements Exception {
  const OrgNotAllowed();
}
