import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/config/app_info.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';

/// D-142: what TickLO wants from this app right now (site_settings, readable
/// by everyone): a minimum build, and a maintenance message.
class AppGate {
  const AppGate({this.minBuild, this.maintenance});
  final int? minBuild;
  final String? maintenance;

  bool get needsUpdate => minBuild != null && AppInfo.build < minBuild!;
  bool get underMaintenance => maintenance?.trim().isNotEmpty == true;

  static const open = AppGate();
}

/// Never blocks the app because of its own failure: offline or an error means open.
final appGateProvider = FutureProvider<AppGate>((ref) async {
  try {
    final row = await ref
        .watch(supabaseClientProvider)
        .from('site_settings')
        .select('app_min_build, app_maintenance')
        .eq('id', 1)
        .maybeSingle();
    if (row == null) return AppGate.open;
    return AppGate(
      minBuild: (row['app_min_build'] as num?)?.toInt(),
      maintenance: (row['app_maintenance'] as String?)?.trim(),
    );
  } on Object {
    return AppGate.open;
  }
});

/// "Open my saved tickets" during maintenance: let the person in for this run.
class MaintenanceDismissed extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

final maintenanceDismissedProvider = NotifierProvider<MaintenanceDismissed, bool>(MaintenanceDismissed.new);
