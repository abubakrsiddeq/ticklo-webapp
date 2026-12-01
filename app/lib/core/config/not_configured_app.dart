import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';

/// Shown when the app was built without env.json (same idea as the web's
/// "needs its Supabase settings" page).
class NotConfiguredApp extends StatelessWidget {
  const NotConfiguredApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      home: const Scaffold(
        body: MessageView(
          icon: Icons.settings_outlined,
          title: 'TickLO needs its Supabase settings',
          body:
              'Copy env.example.json to env.json, fill in the values and run:\n'
              'flutter run --dart-define-from-file=env.json',
        ),
      ),
    );
  }
}
