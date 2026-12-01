import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';

/// My tickets. The list with QR codes (offline, D-037) is the next milestone.
class MyTicketsScreen extends ConsumerWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My tickets')),
      body: user == null
          ? MessageView(
              icon: Icons.confirmation_number_outlined,
              title: 'Log in to see your tickets',
              body: 'Your approved tickets and their QR codes show here.',
              action: FilledButton(onPressed: () => context.push(AppRoutes.login), child: const Text('Log in')),
            )
          : const MessageView(
              icon: Icons.construction_outlined,
              title: 'Coming soon',
              body: 'Your tickets will show here with their QR codes, even without internet.',
            ),
    );
  }
}
