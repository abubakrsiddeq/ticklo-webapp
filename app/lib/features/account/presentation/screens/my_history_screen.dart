import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/history_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/decision_tile.dart';

/// D-078 My history: decisions on my orders, teams and applications.
class MyHistoryScreen extends ConsumerStatefulWidget {
  const MyHistoryScreen({super.key});

  @override
  ConsumerState<MyHistoryScreen> createState() => _MyHistoryScreenState();
}

class _MyHistoryScreenState extends ConsumerState<MyHistoryScreen> {
  int _tab = 0;
  static const _groups = [null, 'payments', 'teams', 'ambassador'];

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(myHistoryProvider);
    return Scaffold(
      appBar: const TAppBar(title: 'My history', subtitle: 'Decisions on your orders, teams and roles'),
      body: Column(
        children: [
          const SizedBox(height: 12),
          ChipTabs(
            tabs: const [ChipTab('All'), ChipTab('Payments'), ChipTab('Teams'), ChipTab('Ambassador')],
            selected: _tab,
            onChanged: (i) => setState(() => _tab = i),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: list.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => MessageView(
                icon: Icons.wifi_off_rounded,
                title: 'Could not load your history',
                action: FilledButton(
                  onPressed: () => ref.invalidate(myHistoryProvider),
                  child: const Text('Try again'),
                ),
              ),
              data: (rows) {
                final shown = rows.where((d) => _groups[_tab] == null || d.group == _groups[_tab]).toList();
                if (shown.isEmpty) {
                  return const MessageView(
                    icon: Icons.history_rounded,
                    title: 'Nothing here yet',
                    body:
                        'When a society or the TickLO team decides something about you, it shows here with the reason.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async => ref.invalidate(myHistoryProvider),
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      for (final (i, d) in shown.indexed)
                        DecisionTile(
                          decision: d,
                          last: i == shown.length - 1,
                          onTap: d.orderId == null ? null : () => context.push(AppRoutes.order(d.orderId!)),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
