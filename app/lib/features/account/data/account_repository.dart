import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';

/// AUTH-08 account deletion, the same as "Request account deletion" on the
/// website: `request_account_deletion` marks the profile and TickLO deletes the
/// account and emails the person. Both app stores require this inside the app
/// (D-106).
class AccountRepository {
  AccountRepository(this._db);
  final SupabaseClient _db;

  /// When deletion was requested, or null.
  Future<DateTime?> deletionRequestedAt(String userId) async {
    final row = await _db.from('profiles').select('deletion_requested_at').eq('id', userId).maybeSingle();
    final v = row?['deletion_requested_at'];
    return v is String ? DateTime.parse(v) : null;
  }

  Future<void> requestDeletion() => _db.rpc<void>('request_account_deletion');
}

final accountRepositoryProvider = Provider((ref) => AccountRepository(ref.watch(supabaseClientProvider)));

/// When the logged-in person asked for their account to be deleted (null = not asked).
final deletionRequestedAtProvider = FutureProvider.autoDispose<DateTime?>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(accountRepositoryProvider).deletionRequestedAt(userId);
});
