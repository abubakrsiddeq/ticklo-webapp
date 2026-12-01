import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Settings passed at build time with `--dart-define-from-file=env.json`
/// (see env.example.json). Everything here ends up inside the app file and
/// can be read by anyone who downloads it, so only PUBLIC values belong here.
/// The anon / publishable key is public by design: Row Level Security in
/// Postgres decides what each user may read or change.
abstract final class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  /// The TickLO website: the /api/app routes (booking, D-105), pages the app links
  /// to (password reset, organizer dashboard) and the email confirmation redirect.
  static const _siteUrl = String.fromEnvironment('SITE_URL', defaultValue: 'https://ticklo.bkrtechsolutions.com');

  /// Without a trailing slash, so `site('/api/app/orders')` never becomes `//api`.
  static String get siteUrl => _siteUrl.endsWith('/') ? _siteUrl.substring(0, _siteUrl.length - 1) : _siteUrl;

  /// Where Google / Apple login in the browser returns to the app (D-107). Must be in
  /// Supabase > Authentication > URL Configuration > Redirect URLs, and matches the
  /// URL scheme in Info.plist and the intent filter in AndroidManifest.xml.
  static const oauthRedirect = 'com.bkrtechsolutions.ticklo://login-callback';

  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  static Uri site(String path) => Uri.parse('$siteUrl$path');

  /// Why these settings must not be used, or null when they are fine.
  static String? get problem => checkSettings(
    supabaseUrl: supabaseUrl,
    supabaseKey: supabaseAnonKey,
    siteUrl: siteUrl,
    allowLocalHttp: kDebugMode,
  );
}

/// Refuses settings that would be a security hole (see SECURITY.md):
/// a secret / service role key (bypasses all RLS for anyone who unpacks the
/// app) and plain http addresses outside local development.
@visibleForTesting
String? checkSettings({
  required String supabaseUrl,
  required String supabaseKey,
  required String siteUrl,
  required bool allowLocalHttp,
}) {
  if (supabaseUrl.isEmpty || supabaseKey.isEmpty) {
    return 'SUPABASE_URL and SUPABASE_ANON_KEY are missing.';
  }
  if (supabaseKey.startsWith('sb_secret_') || _jwtRole(supabaseKey) == 'service_role') {
    return 'SUPABASE_ANON_KEY is a secret (service role) key. Use the anon or publishable key; '
        'the secret key must never be put in the app.';
  }
  for (final (name, value) in [('SUPABASE_URL', supabaseUrl), ('SITE_URL', siteUrl)]) {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasAuthority) return '$name is not a valid address.';
    final local = const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
    if (uri.scheme != 'https' && !(allowLocalHttp && local && uri.scheme == 'http')) {
      return '$name must start with https://';
    }
  }
  return null;
}

/// The "role" claim of a legacy Supabase JWT key, or null for other keys.
String? _jwtRole(String key) {
  final parts = key.split('.');
  if (parts.length != 3) return null;
  try {
    final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
    return payload is Map<String, dynamic> ? payload['role'] as String? : null;
  } on FormatException {
    return null;
  }
}
