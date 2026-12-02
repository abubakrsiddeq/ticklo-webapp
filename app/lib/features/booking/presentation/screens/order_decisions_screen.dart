import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/history_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/decision_tile.dart';

/// Every decision on one order: who decided, when and why (D-078).
class OrderDecisionsScreen extends ConsumerWidget {
  const OrderDecisionsScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(orderHistoryProvider(orderId));
    return Scaffold(
      appBar: const TAppBar(title: 'Decisions on this order'),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load',
          action: FilledButton(
            onPressed: () => ref.invalidate(orderHistoryProvider(orderId)),
            child: const Text('Try again'),
          ),
        ),
        data: (rows) => rows.isEmpty
            ? const MessageView(
                icon: Icons.history_rounded,
                title: 'No decisions yet',
                body: 'When the society approves or rejects your payment, it shows here with the reason.',
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [for (final (i, d) in rows.indexed) DecisionTile(decision: d, last: i == rows.length - 1)],
              ),
      ),
    );
  }
}
