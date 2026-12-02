import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/router/app_router.dart';
import 'package:ticklo/core/theme/app_theme.dart';

class TickloApp extends ConsumerWidget {
  const TickloApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'TickLO',
      debugShowCheckedModeBanner: false,
      // D-112: always light, even when the phone is in dark mode.
      theme: buildTheme(Brightness.light),
      themeMode: ThemeMode.light,
      routerConfig: ref.watch(routerProvider),
    );
  }
}
