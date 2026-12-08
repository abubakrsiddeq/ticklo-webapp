import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/router/app_router.dart';
import 'package:ticklo/core/router/web_link_handler.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/auth/presentation/after_login.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/system/presentation/app_gate_view.dart';

class TickloApp extends ConsumerWidget {
  const TickloApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    // D-132: TickLO website links (WhatsApp, Instagram, SMS) open here when the app is installed.
    ref.watch(webLinksProvider);
    // Logged in (also when Google / Apple login finishes in the browser and the
    // app opens again): leave the login screens for where the person was going.
    ref.listen(authStateProvider, (previous, next) {
      if (next.value == null) return;
      final uri = router.routerDelegate.currentConfiguration.uri;
      if (isAuthRoute(uri.path)) goAfterLoginWith(router, ref, uri.queryParameters['next']);
    });
    return MaterialApp.router(
      title: 'TickLO',
      debugShowCheckedModeBanner: false,
      // D-112: always light, even when the phone is in dark mode.
      theme: buildTheme(Brightness.light),
      themeMode: ThemeMode.light,
      routerConfig: router,
      scrollBehavior: const _SmoothScroll(),
      // D-142: "Update required" and "Quick maintenance" in front of everything.
      builder: (context, child) => AppGateView(child: child ?? const SizedBox.shrink()),
    );
  }
}

/// Bouncy, always-scrollable lists everywhere (pull to refresh works on short lists too).
class _SmoothScroll extends MaterialScrollBehavior {
  const _SmoothScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
