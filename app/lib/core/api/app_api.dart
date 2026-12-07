import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';

/// The answer from a /api/app route: the website's ActionResult shape.
class ApiResult {
  const ApiResult({
    required this.ok,
    this.data,
    this.error,
    this.fieldErrors = const {},
    this.code,
    this.redirect,
    this.message,
  });

  final bool ok;
  final Object? data;
  final String? error;
  final Map<String, String> fieldErrors;
  final String? code;

  /// D-133: the website page the action would have gone to next (e.g. the new event).
  final String? redirect;

  /// D-133: the action's own success line ("Approved, tickets sent.").
  final String? message;

  factory ApiResult.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return const ApiResult(ok: false, error: 'Unexpected answer from TickLO.');
    final fe = json['fieldErrors'];
    return ApiResult(
      ok: json['ok'] == true,
      data: json['data'],
      error: json['error'] as String?,
      code: json['code'] as String?,
      redirect: json['redirect'] as String?,
      message: json['message'] as String?,
      fieldErrors: fe is Map ? {for (final e in fe.entries) '${e.key}': '${e.value}'} : const {},
    );
  }
}

/// Why a call to the website did not get an answer. Messages are safe to show.
class ApiFailure implements Exception {
  const ApiFailure(this.kind, this.message);
  final ApiFailureKind kind;
  final String message;
  @override
  String toString() => message;
}

enum ApiFailureKind { offline, notLoggedIn, websiteOutdated, rateLimited, server }

/// Calls the TickLO website's /api/app/* routes (D-105) with the user's
/// Supabase access token. Used for what must run on the server with the
/// website's code: booking, code checks, payment proof upload (file type and
/// hash computed by the server), cancel, and the emails they send.
/// Only ever talks to [Env.siteUrl] over https (checked at start, D-102).
class AppApi {
  AppApi(this._db, {http.Client? client}) : _http = client ?? http.Client();

  final SupabaseClient _db;
  final http.Client _http;

  static const _timeout = Duration(seconds: 45);

  Future<ApiResult> postJson(String path, Map<String, Object?> body) async {
    final headers = await _headers();
    return _send(
      () => _http.post(
        Env.site('/api/app$path'),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode(body),
      ),
    );
  }

  /// Multipart form with files (payment screenshot, student card).
  Future<ApiResult> postForm(
    String path, {
    required Map<String, String> fields,
    required List<http.MultipartFile> files,
  }) async {
    final headers = await _headers();
    return _send(() async {
      final req = http.MultipartRequest('POST', Env.site('/api/app$path'))
        ..headers.addAll(headers)
        ..fields.addAll(fields)
        ..files.addAll(files);
      return http.Response.fromStream(await _http.send(req));
    });
  }

  Future<Map<String, String>> _headers() async {
    var session = _db.auth.currentSession;
    if (session == null) throw const ApiFailure(ApiFailureKind.notLoggedIn, 'Please log in again.');
    if (session.isExpired) {
      try {
        session = (await _db.auth.refreshSession()).session ?? session;
      } on AuthException {
        throw const ApiFailure(ApiFailureKind.notLoggedIn, 'Please log in again.');
      }
    }
    return {'Authorization': 'Bearer ${session.accessToken}', 'Accept': 'application/json'};
  }

  Future<ApiResult> _send(Future<http.Response> Function() call) async {
    final http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on SocketException {
      throw _offline;
    } on TimeoutException {
      throw _offline;
    } on http.ClientException {
      throw _offline;
    } on HandshakeException {
      throw _offline;
    }
    switch (res.statusCode) {
      case 404:
        // The website was not updated with the app routes yet.
        throw const ApiFailure(ApiFailureKind.websiteOutdated, 'This needs a TickLO website update.');
      case 401:
        throw const ApiFailure(ApiFailureKind.notLoggedIn, 'Please log in again.');
      case 429:
        throw ApiFailure(ApiFailureKind.rateLimited, _errorOf(res) ?? 'Too many tries. Please wait a few minutes.');
    }
    Object? json;
    try {
      json = jsonDecode(res.body);
    } on FormatException {
      throw const ApiFailure(ApiFailureKind.server, 'TickLO could not answer right now. Please try again.');
    }
    final result = ApiResult.fromJson(json);
    if (res.statusCode >= 500 && !result.ok) {
      throw ApiFailure(ApiFailureKind.server, result.error ?? 'Something went wrong. Please try again.');
    }
    return result;
  }

  String? _errorOf(http.Response res) {
    try {
      final j = jsonDecode(res.body);
      return j is Map<String, dynamic> ? j['error'] as String? : null;
    } on FormatException {
      return null;
    }
  }

  static const _offline = ApiFailure(ApiFailureKind.offline, 'No internet. Check your connection and try again.');
}

final appApiProvider = Provider((ref) => AppApi(ref.watch(supabaseClientProvider)));
