import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/offline_banner.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:ticklo/features/tickets/presentation/widgets/pending_order_tile.dart';
import 'package:ticklo/features/tickets/presentation/widgets/ticket_group_card.dart';

/// TKT-01: bookings in progress, upcoming and past tickets. Works offline
/// from the copy saved on the phone.
class MyTicketsScreen extends ConsumerWidget {
  const MyTicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('My tickets')),
        body: MessageView(
          icon: Icons.confirmation_number_outlined,
          title: 'Log in to see your tickets',
          body: 'Your approved tickets and their QR codes show here, also without internet.',
          action: FilledButton(onPressed: () => context.push(AppRoutes.login), child: const Text('Log in')),
        ),
      );
    }

    final tickets = ref.watch(myTicketsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('My tickets')),
      body: switch (tickets) {
        AsyncData(:final value) => _TicketsList(data: value),
        AsyncError() => MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load your tickets',
          body: 'Connect to the internet once. After that your tickets also open without internet.',
          action: OutlinedButton(onPressed: () => ref.invalidate(myTicketsProvider), child: const Text('Try again')),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _TicketsList extends ConsumerWidget {
  const _TicketsList({required this.data});
  final MyTickets data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final (:upcoming, :past) = groupTickets(data.tickets, now);
    final pending = data.pendingOrders.where((o) => o.isActive(now)).toList();
    final isEmpty = upcoming.isEmpty && past.isEmpty && pending.isEmpty;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(text, style: theme.textTheme.titleMedium),
    );

    return RefreshIndicator(
      onRefresh: () => ref.read(myTicketsProvider.notifier).refresh(),
      child: isEmpty
          ? ListView(
              // Scrollable so pull to refresh also works on the empty screen.
              children: [
                if (data.isOffline) Padding(padding: const EdgeInsets.all(16), child: _offline(data)),
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.6,
                  child: MessageView(
                    icon: Icons.confirmation_number_outlined,
                    title: 'No tickets yet',
                    body: 'When you book an event, your tickets will appear here.',
                    action: FilledButton(
                      onPressed: () => context.go(AppRoutes.events),
                      child: const Text('Browse events'),
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                if (data.isOffline) ...[_offline(data), const SizedBox(height: 12)],
                if (pending.isNotEmpty) ...[
                  heading('Bookings in progress'),
                  for (final o in pending) ...[PendingOrderTile(order: o), const SizedBox(height: 8)],
                  const SizedBox(height: 8),
                ],
                if (upcoming.isNotEmpty) ...[
                  heading('Upcoming'),
                  for (final g in upcoming) ...[TicketGroupCard(group: g), const SizedBox(height: 16)],
                ],
                if (past.isNotEmpty) ...[
                  heading('Past'),
                  for (final g in past) ...[TicketGroupCard(group: g, dimmed: true), const SizedBox(height: 16)],
                ],
              ],
            ),
    );
  }

  Widget _offline(MyTickets data) => OfflineBanner(
    message: 'No internet. Showing tickets saved on this phone (updated ${formatShortDateTime(data.updatedAt)}).',
  );
}
