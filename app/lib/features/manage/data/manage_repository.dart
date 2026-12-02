import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/api/app_api.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/manage/domain/managed_session.dart';

/// Session managers (FES-12, D-111). Reading and check-in use the Postgres
/// functions (can_manage_session inside); team decisions and results go
/// through the website so emails and page refreshes happen.
class ManageRepository {
  ManageRepository(this._db, this._api);
  final SupabaseClient _db;
  final AppApi _api;

  Future<List<ManagedSession>> sessions() async {
    final rows = await _db.rpc<List<dynamic>>('my_managed_sessions');
    return rows.cast<Map<String, dynamic>>().map(ManagedSession.fromRow).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  Future<List<SessionAttendee>> attendees(String sessionId) async {
    final rows = await _db.rpc<List<dynamic>>('session_attendees', params: {'p_session_id': sessionId});
    return rows.cast<Map<String, dynamic>>().map(SessionAttendee.fromRow).toList();
  }

  Future<List<SessionTeam>> teams(String sessionId) async {
    final rows = await _db.rpc<List<dynamic>>('session_registrations', params: {'p_session_id': sessionId});
    return rows.cast<Map<String, dynamic>>().map(SessionTeam.fromRow).toList();
  }

  /// Returns null when checked in, or the problem.
  Future<String?> checkIn({required String sessionId, required String ticketId}) async {
    final data = await _db.rpc<Object?>(
      'manual_session_check_in',
      params: {'p_ticket_id': ticketId, 'p_session_id': sessionId, 'p_device': 'session page (app)'},
    );
    final result = data is Map ? data['result'] : null;
    return switch (result) {
      'ok' => null,
      'already_used' => 'Already checked in.',
      'not_allowed' => 'Check-in is open from when the event is live until 6 hours after it ends.',
      _ => "This ticket can't be checked in here.",
    };
  }

  Future<String?> decide({
    required String sessionId,
    required String registrationId,
    required bool approve,
    String? reason,
  }) => _post('/manage/decide', {
    'session_id': sessionId,
    'registration_id': registrationId,
    'approve': approve,
    'reason': reason,
  });

  Future<String?> saveResults({
    required String sessionId,
    required List<Map<String, String?>> results,
    required bool publish,
  }) => _post('/manage/results', {'session_id': sessionId, 'results': results, 'publish': publish});

  /// null when it worked, else the message.
  Future<String?> _post(String path, Map<String, Object?> body) async {
    try {
      final res = await _api.postJson(path, body);
      return res.ok ? null : (res.error ?? 'Something went wrong.');
    } on ApiFailure catch (e) {
      return e.kind == ApiFailureKind.websiteOutdated ? 'This works on the TickLO website for now.' : e.message;
    }
  }
}

final manageRepositoryProvider = Provider(
  (ref) => ManageRepository(ref.watch(supabaseClientProvider), ref.watch(appApiProvider)),
);

final managedSessionsProvider = FutureProvider.autoDispose<List<ManagedSession>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(manageRepositoryProvider).sessions();
});

final sessionAttendeesProvider = FutureProvider.autoDispose.family<List<SessionAttendee>, String>((ref, id) {
  return ref.watch(manageRepositoryProvider).attendees(id);
});

final sessionTeamsProvider = FutureProvider.autoDispose.family<List<SessionTeam>, String>((ref, id) {
  return ref.watch(manageRepositoryProvider).teams(id);
});
