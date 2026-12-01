import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/scanner/data/device_label.dart';
import 'package:ticklo/features/scanner/domain/attendee.dart';
import 'package:ticklo/features/scanner/domain/scan_counts.dart';
import 'package:ticklo/features/scanner/domain/scan_doors.dart';
import 'package:ticklo/features/scanner/domain/scan_event.dart';
import 'package:ticklo/features/scanner/domain/scan_result.dart';
import 'package:ticklo/features/scanner/domain/scanner_failure.dart';

/// Every scanner call goes to the server, which decides everything: who may
/// scan, whether the QR is genuine (signature checked with a key the app
/// never has), and the atomic "let in once" check-in. The app only shows the
/// answer. Online only (D-104): nothing is let in without that answer.
class ScannerRepository {
  ScannerRepository(this._db);
  final SupabaseClient _db;

  Future<List<ScanEvent>> myScanEvents() => _guard(() async {
    final rows = await _db.rpc<List<dynamic>>('my_scan_events');
    return [for (final r in rows) ScanEvent.fromRow(r as Map<String, dynamic>)];
  });

  Future<ScanDoors> doors(String eventId) => _guard(
    () async => ScanDoors.fromJson(await _db.rpc<Object?>('my_scan_sessions', params: {'p_event_id': eventId})),
  );

  /// The event has printed (paper) tickets, so the gate can also sell them (D-042).
  Future<bool> hasPrinted(String eventId) =>
      _guard(() async => await _db.rpc<Object?>('event_has_printed', params: {'p_event_id': eventId}) == true);

  /// Main gate: scan-verify. A festival session: scan-session (D-104).
  Future<ScanResult> scan({required String token, required String eventId, String? sessionId}) => _guard(() async {
    final device = await DeviceLabel.get();
    final code = token.trim();
    final res = await _db.functions.invoke(
      sessionId == null ? 'scan-verify' : 'scan-session',
      body: {
        'token': code.length > 200 ? code.substring(0, 200) : code,
        'event_id': eventId,
        'session_id': ?sessionId,
        'device': device,
      },
    );
    final data = res.data;
    if (data is! Map<String, dynamic> || data['result'] is! String) {
      throw const ScannerFailure(ScannerFailureKind.unknown, 'No result from the server.');
    }
    return ScanResult.fromJson(data);
  });

  Future<ScanCounts?> counts({required String eventId, String? sessionId}) => _guard(() async {
    final data = sessionId == null
        ? await _db.rpc<Object?>('event_stats', params: {'p_event_id': eventId})
        : await _db.rpc<Object?>('session_counts', params: {'p_session_id': sessionId});
    return ScanCounts.fromJson(data);
  });

  Future<List<Attendee>> attendees({required String eventId, String? sessionId}) => _guard(() async {
    final rows = sessionId == null
        ? await _db.rpc<List<dynamic>>('scanner_attendees', params: {'p_event_id': eventId})
        : await _db.rpc<List<dynamic>>('scanner_session_attendees', params: {'p_session_id': sessionId});
    return [for (final r in rows) Attendee.fromRow(r as Map<String, dynamic>, forSession: sessionId != null)];
  });

  /// "Find by name" check-in for a guest whose QR does not scan.
  Future<ScanResult> manualCheckIn({required String ticketId, String? sessionId}) => _guard(() async {
    final device = '${await DeviceLabel.get()} (manual)';
    final data = sessionId == null
        ? await _db.rpc<Object?>('manual_check_in', params: {'p_ticket_id': ticketId, 'p_device': device})
        : await _db.rpc<Object?>(
            'manual_session_check_in',
            params: {'p_ticket_id': ticketId, 'p_session_id': sessionId, 'p_device': device},
          );
    return ScanResult.fromJson(data is Map<String, dynamic> ? data : const {'result': 'invalid'});
  });

  /// D-093: takes back a check-in made by mistake. Returns whether a paper
  /// ticket stays marked sold.
  Future<bool> undo({required String ticketId, String? sessionId}) => _guard(() async {
    final device = '${await DeviceLabel.get()} (undo)';
    final data = await _db.rpc<Object?>(
      'undo_check_in',
      params: {'p_ticket_id': ticketId, 'p_session_id': sessionId, 'p_device': device},
    );
    return data is Map<String, dynamic> && data['still_sold'] == true;
  });

  /// D-042: an unsold paper ticket scanned at the gate was paid here.
  Future<bool> recordGateSale({required String ticketId, required String method}) => _guard(() async {
    final data = await _db.rpc<Object?>('record_gate_sale', params: {'p_ticket_id': ticketId, 'p_method': method});
    return data is Map<String, dynamic> && data['result'] == 'ok';
  });

  /// Turns every error into a [ScannerFailure] with a message for the volunteer.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on ScannerFailure {
      rethrow;
    } on FunctionException catch (e) {
      if (e.status == 404) {
        throw const ScannerFailure(ScannerFailureKind.serverOutdated, 'This needs a TickLO server update.');
      }
      throw const ScannerFailure(ScannerFailureKind.unknown, 'Could not check. Scan again.');
    } on PostgrestException catch (e) {
      // Our functions raise 'TL:<CODE>' with a readable detail (e.g. TL:UNDO_NOT_ALLOWED).
      if (e.message.startsWith('TL:') && e.details is String && (e.details as String).isNotEmpty) {
        throw ScannerFailure(ScannerFailureKind.refused, e.details as String);
      }
      throw const ScannerFailure(ScannerFailureKind.unknown, 'Something went wrong. Try again.');
    } on AuthException {
      throw const ScannerFailure(ScannerFailureKind.refused, 'Please log in again.');
    } on SocketException {
      throw _offline;
    } on TimeoutException {
      throw _offline;
    } on http.ClientException {
      throw _offline;
    } on HandshakeException {
      throw _offline;
    }
  }

  static const _offline = ScannerFailure(ScannerFailureKind.offline, 'No internet. Scanning needs a connection.');
}

final scannerRepositoryProvider = Provider((ref) => ScannerRepository(ref.watch(supabaseClientProvider)));
