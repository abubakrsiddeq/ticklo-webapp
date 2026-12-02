import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/account/domain/decision.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';

/// D-078: decisions about my payments, reports, teams and applications.
class HistoryRepository {
  HistoryRepository(this._db);
  final SupabaseClient _db;

  Future<List<Decision>> mine({String? orderId, int limit = 100}) async {
    final rows = await _db.rpc<List<dynamic>>(
      'my_decision_history',
      params: {'p_order_id': orderId, 'p_limit': limit, 'p_offset': 0},
    );
    return rows.cast<Map<String, dynamic>>().map(Decision.fromRow).toList();
  }
}

final historyRepositoryProvider = Provider((ref) => HistoryRepository(ref.watch(supabaseClientProvider)));

final myHistoryProvider = FutureProvider.autoDispose<List<Decision>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(historyRepositoryProvider).mine();
});

final orderHistoryProvider = FutureProvider.autoDispose.family<List<Decision>, String>((ref, orderId) {
  return ref.watch(historyRepositoryProvider).mine(orderId: orderId);
});
