import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/env.dart';
import 'core/router.dart';
import 'core/theme.dart';
import 'core/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!Env.isConfigured) {
    runApp(const _NotConfiguredApp());
    return;
  }
  // The session is stored on the device and refreshed automatically.
  await Supabase.initialize(url: Env.supabaseUrl, publishableKey: Env.supabaseAnonKey);
  runApp(const ProviderScope(child: TickloApp()));
}

class TickloApp extends ConsumerWidget {
  const TickloApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'TickLO',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

/// Shown when the app was built without env.json (same idea as the web's
/// "needs its Supabase settings" page).
class _NotConfiguredApp extends StatelessWidget {
  const _NotConfiguredApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: MessageView(
          icon: Icons.settings_outlined,
          title: 'TickLO needs its Supabase settings',
          body: 'Copy env.example.json to env.json, fill in the values and run:\n'
              'flutter run --dart-define-from-file=env.json',
        ),
      ),
    );
  }
}
