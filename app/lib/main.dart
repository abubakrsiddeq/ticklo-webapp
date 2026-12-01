import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/app.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/config/not_configured_app.dart';

/// Starts Supabase, then the app. Nothing else belongs here.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Env.isConfigured) {
    runApp(const NotConfiguredApp());
    return;
  }
  // The session is stored on the device and refreshed automatically.
  await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
  runApp(const ProviderScope(child: TickloApp()));
}
