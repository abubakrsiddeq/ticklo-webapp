import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'package:ticklo/core/api/app_api.dart';

/// Thrown when a website action says no. [message] is safe to show.
class ActionFailure implements Exception {
  const ActionFailure(this.message, {this.fieldErrors = const {}, this.code});
  final String message;
  final Map<String, String> fieldErrors;
  final String? code;
  @override
  String toString() => message;
}

/// D-133: runs the website's own organizer and admin actions through
/// POST /api/app/action, as the logged-in user. The website checks the
/// society role (or admin), validates, writes, emails and logs exactly as when
/// the same button is pressed on the website. The app never decides who may do
/// what; it only hides buttons that would be refused anyway.
class OrgActions {
  OrgActions(this._api);
  final AppApi _api;

  /// Marks the FormData argument in [args] for [runForm].
  static const form = r'$form';

  /// Runs [name] with JSON [args]; returns the result's data. Throws
  /// [ActionFailure] when the action refuses, [ApiFailure] when offline.
  Future<ApiResult> run(String name, List<Object?> args) async {
    final res = await _api.postJson('/action', {'name': name, 'args': args});
    return _check(res);
  }

  /// Same, with a form: [fields] and [files] become the FormData that replaces
  /// [form] in [args] (posters, logos, proof documents). [repeated] are fields
  /// sent more than once under one name (`form.getAll` on the website, e.g.
  /// milestones or ticket types); they go as plain text parts.
  Future<ApiResult> runForm(
    String name,
    List<Object?> args, {
    Map<String, String> fields = const {},
    List<http.MultipartFile> files = const [],
    List<(String, String)> repeated = const [],
  }) async {
    final res = await _api.postForm(
      '/action',
      fields: {r'$name': name, r'$args': jsonEncode(args), ...fields},
      files: [for (final (k, v) in repeated) http.MultipartFile.fromString(k, v), ...files],
    );
    return _check(res);
  }

  ApiResult _check(ApiResult res) {
    if (res.ok) return res;
    if (res.code == 'bad_request') {
      throw const ActionFailure('This needs a TickLO website update.', code: 'bad_request');
    }
    throw ActionFailure(
      res.error ?? 'That did not work. Please try again.',
      fieldErrors: res.fieldErrors,
      code: res.code,
    );
  }
}

final orgActionsProvider = Provider((ref) => OrgActions(ref.watch(appApiProvider)));

/// A message for any error from an action or a query.
String actionError(Object e, {String fallback = 'That did not work. Please try again.'}) {
  if (e is ActionFailure) return e.message;
  if (e is ApiFailure) return e.message;
  return fallback;
}
