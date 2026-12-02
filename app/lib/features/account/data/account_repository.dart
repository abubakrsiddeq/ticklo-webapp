import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/api/app_api.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';

/// A society team I am in (my_org_memberships): owner, member or gate volunteer.
class Membership {
  const Membership({
    required this.orgId,
    required this.orgName,
    required this.orgSlug,
    required this.role,
    this.logoUrl,
  });
  final String orgId;
  final String orgName;
  final String orgSlug;

  /// owner, member or scanner (shown as Gate volunteer).
  final String role;
  final String? logoUrl;

  String get roleLabel => switch (role) {
    'owner' => 'Owner',
    'member' => 'Member',
    _ => 'Gate volunteer',
  };
}

/// Account things (AUTH-04/08, D-093, D-111): deletion request, my society
/// teams and leaving one, and "Contact us".
class AccountRepository {
  AccountRepository(this._db, this._api);
  final SupabaseClient _db;
  final AppApi _api;

  /// When deletion was requested, or null.
  Future<DateTime?> deletionRequestedAt(String userId) async {
    final row = await _db.from('profiles').select('deletion_requested_at').eq('id', userId).maybeSingle();
    final v = row?['deletion_requested_at'];
    return v is String ? DateTime.parse(v) : null;
  }

  Future<void> requestDeletion() => _db.rpc<void>('request_account_deletion');

  Future<List<Membership>> memberships() async {
    final rows = (await _db.rpc<List<dynamic>>('my_org_memberships')).cast<Map<String, dynamic>>();
    if (rows.isEmpty) return const [];
    final logos = await _db.from('organizations').select('id, logo_url').inFilter('id', [
      for (final r in rows) r['org_id'] as String,
    ]);
    final logoOf = {for (final l in logos) l['id'] as String: l['logo_url'] as String?};
    return [
      for (final r in rows)
        Membership(
          orgId: r['org_id'] as String,
          orgName: r['org_name'] as String,
          orgSlug: r['org_slug'] as String,
          role: r['role'] as String,
          logoUrl: logoOf[r['org_id']],
        ),
    ];
  }

  /// D-093: Members and gate volunteers can leave; an Owner hands over first.
  Future<void> leave(String orgId) => _db.rpc<void>('leave_org', params: {'p_org_id': orgId});

  /// Returns null when sent, or the problem to show.
  Future<String?> contact({required String topic, required String message}) async {
    try {
      final res = await _api.postJson('/contact', {'topic': topic, 'message': message});
      return res.ok ? null : (res.error ?? 'Could not send your message.');
    } on ApiFailure catch (e) {
      return e.kind == ApiFailureKind.websiteOutdated
          ? 'Sending from the app is not ready yet. Email ticklopakistan@gmail.com.'
          : e.message;
    }
  }
}

final accountRepositoryProvider = Provider(
  (ref) => AccountRepository(ref.watch(supabaseClientProvider), ref.watch(appApiProvider)),
);

/// When the logged-in person asked for their account to be deleted (null = not asked).
final deletionRequestedAtProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(accountRepositoryProvider).deletionRequestedAt(userId);
});

final membershipsProvider = FutureProvider.autoDispose<List<Membership>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(accountRepositoryProvider).memberships();
});
