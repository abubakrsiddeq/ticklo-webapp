import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/api/app_api.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/team_entry.dart';

/// Result of registering or paying: the order to pay (or that is confirmed),
/// or none when the team applied and waits for shortlisting.
class TeamResult {
  const TeamResult({required this.orderId, required this.orderStatus});
  final String? orderId;
  final String? orderStatus;
}

/// Competition registrations (FES-10/11, D-111). Registering and paying go
/// through the website's /api/app/teams routes (same code, same emails);
/// reading and changing members use the Postgres functions directly, which
/// check everything again.
class TeamsRepository {
  TeamsRepository(this._db, this._api);
  final SupabaseClient _db;
  final AppApi _api;

  Future<List<TeamEntry>> mine() async {
    final (rows, payBy) = await (
      _db.rpc<List<dynamic>>('my_team_registrations'),
      _db.from('team_registrations').select('id, pay_by'),
    ).wait;
    final byId = {for (final r in payBy) r['id'] as String: r['pay_by']};
    return [
      for (final r in rows.cast<Map<String, dynamic>>()) TeamEntry.fromRow({...r, 'pay_by': byId[r['id']]}),
    ];
  }

  /// The team as stored (members and team answers), for "Change members".
  Future<({String teamName, List<Map<String, dynamic>> members, Map<String, dynamic> answers})?> stored(
    String id,
  ) async {
    final row = await _db.from('team_registrations').select('team_name, members, answers').eq('id', id).maybeSingle();
    if (row == null) return null;
    return (
      teamName: row['team_name'] as String? ?? '',
      members: (row['members'] as List).cast<Map<String, dynamic>>(),
      answers: row['answers'] as Map<String, dynamic>? ?? const {},
    );
  }

  Future<TeamResult> register({
    required String sessionId,
    required String teamName,
    required List<Map<String, Object>> members,
    required Map<String, Object> answers,
    required String? code,
    required ({String fullName, String phone})? leader,
  }) async {
    final res = await _call(
      () => _api.postJson('/teams', {
        'session_id': sessionId,
        'team_name': teamName,
        'members': members,
        'answers': answers,
        'code': code,
        'leader_profile': leader == null ? null : {'full_name': leader.fullName, 'phone': leader.phone},
      }),
    );
    final order = (res.data as Map<String, dynamic>?)?['order'];
    return order is Map<String, dynamic>
        ? TeamResult(orderId: order['order_id'] as String?, orderStatus: order['status'] as String?)
        : const TeamResult(orderId: null, orderStatus: null);
  }

  Future<TeamResult> pay(String registrationId, {String? code}) async {
    final res = await _call(() => _api.postJson('/teams/$registrationId/pay', {'code': code}));
    final data = res.data as Map<String, dynamic>? ?? const {};
    return TeamResult(orderId: data['order_id'] as String?, orderStatus: data['status'] as String?);
  }

  Future<void> withdraw(String registrationId) =>
      _call(() => _api.postJson('/teams/$registrationId/withdraw', const {}));

  /// D-064: the lead changes members until the competition starts.
  Future<void> update({
    required String registrationId,
    required String teamName,
    required List<Map<String, Object>> members,
    required Map<String, Object> answers,
  }) async {
    try {
      await _db.rpc<void>(
        'update_team_members',
        params: {
          'p_registration_id': registrationId,
          'p_team_name': teamName,
          'p_members': members,
          'p_answers': answers,
        },
      );
    } on PostgrestException catch (e) {
      final detail = e.details;
      throw BookingFailure(
        detail is String && detail.isNotEmpty ? detail : 'Could not save the team. Please try again.',
      );
    }
  }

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

final teamsRepositoryProvider = Provider(
  (ref) => TeamsRepository(ref.watch(supabaseClientProvider), ref.watch(appApiProvider)),
);

final myTeamsProvider = FutureProvider.autoDispose<List<TeamEntry>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(teamsRepositoryProvider).mine();
});
