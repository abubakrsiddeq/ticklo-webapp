import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/app.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/config/not_configured_app.dart';
import 'package:ticklo/core/security/secure_pkce_storage.dart';
import 'package:ticklo/core/security/secure_session_storage.dart';
import 'package:ticklo/core/security/secure_store.dart';
import 'package:ticklo/core/settings/app_prefs.dart';

/// Starts Supabase, then the app. Nothing else belongs here.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait only: tickets, QR codes and the gate scanner are used upright (D-106).
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final problem = Env.problem;
  if (problem != null) {
    runApp(NotConfiguredApp(problem: problem));
    return;
  }
  await SecureStore.wipeOnFreshInstall();
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseAnonKey,
    // Login session and PKCE verifier in Keychain / Keystore (SECURITY.md).
    authOptions: const FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      pkceAsyncStorage: SecurePkceStorage(),
    ),
    // Supabase's debug logs can contain tokens; keep them off.
    debug: false,
  );
  final prefs = AppPrefs(await SharedPreferences.getInstance());
  runApp(
    ProviderScope(
      overrides: [appPrefsProvider.overrideWithValue(prefs)],
      retry: retryOnlyNetwork,
      child: const TickloApp(),
    ),
  );
}

/// Riverpod retries failed loads by default for a long time, which kept screens
/// spinning before showing an error. A refused query (database answer) is shown
/// at once; a network problem is tried once more after a short pause.
Duration? retryOnlyNetwork(int retryCount, Object error) {
  if (error is PostgrestException || error is AuthException || retryCount >= 1) return null;
  return const Duration(milliseconds: 800);
}
