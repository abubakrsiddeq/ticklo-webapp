import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_event.dart';
import 'package:ticklo/features/ambassador/domain/ambassador_stats.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';

/// Ambassador numbers (AMB-05, AMB-13): the same Postgres functions as the
/// website's ambassador pages. Read only.
class AmbassadorRepository {
  AmbassadorRepository(this._db);
  final SupabaseClient _db;

  Future<List<AmbassadorEvent>> myEvents() async {
    final rows = await _db.rpc<List<dynamic>>('my_ambassador_events');
    return rows.cast<Map<String, dynamic>>().map(AmbassadorEvent.fromRow).toList();
  }

  Future<AmbassadorStats?> stats(String eventId) async {
    final data = await _db.rpc<dynamic>('my_ambassador_stats', params: {'p_event_id': eventId});
    return data is Map<String, dynamic> && data['me'] != null ? AmbassadorStats.fromJson(data) : null;
  }
}

final ambassadorRepositoryProvider = Provider((ref) => AmbassadorRepository(ref.watch(supabaseClientProvider)));

final myAmbassadorEventsProvider = FutureProvider.autoDispose<List<AmbassadorEvent>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(ambassadorRepositoryProvider).myEvents();
});

final ambassadorStatsProvider = FutureProvider.autoDispose.family<AmbassadorStats?, String>((ref, eventId) {
  return ref.watch(ambassadorRepositoryProvider).stats(eventId);
});
