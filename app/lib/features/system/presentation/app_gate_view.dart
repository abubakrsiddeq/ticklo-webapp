import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/config/app_info.dart';
import 'package:ticklo/core/router/app_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/widgets/edge_state.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/system/data/app_gate_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// D-142: "Update required" and "Quick maintenance" (design 124) in front of
/// the whole app, from site_settings. Checked at start and whenever the app
/// comes back to the front. TickLO admins are let through maintenance so they
/// can turn it off again.
class AppGateView extends ConsumerStatefulWidget {
  const AppGateView({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppGateView> createState() => _AppGateViewState();
}

class _AppGateViewState extends ConsumerState<AppGateView> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: () => ref.invalidate(appGateProvider));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _update() async {
    final store = AppInfo.storeUrl;
    if (store == null) {
      await openSite('/');
    } else {
      await launchUrl(Uri.parse(store), mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final gate = ref.watch(appGateProvider).value ?? AppGate.open;
    if (gate.needsUpdate) {
      return Scaffold(
        body: SafeArea(
          child: EdgeState(
            icon: Icons.system_update_rounded,
            title: 'Update required',
            body: 'This version of TickLO is out of date; update the app to keep scanning and booking.',
            actionLabel: 'Update TickLO',
            onAction: _update,
          ),
        ),
      );
    }
    final admin = ref.watch(profileProvider.select((p) => p.value?.isAdmin == true));
    if (gate.underMaintenance && !admin && !ref.watch(maintenanceDismissedProvider)) {
      return Scaffold(
        body: SafeArea(
          child: EdgeState(
            icon: Icons.build_outlined,
            title: 'Quick maintenance',
            body: '${gate.maintenance!.trim()}\n\nYour saved tickets still open offline.',
            actionLabel: 'Open my saved tickets',
            onAction: () {
              ref.read(maintenanceDismissedProvider.notifier).dismiss();
              ref.read(routerProvider).go(AppRoutes.tickets);
            },
            secondaryLabel: 'Try again',
            onSecondary: () => ref.invalidate(appGateProvider),
          ),
        ),
      );
    }
    return widget.child;
  }
}
