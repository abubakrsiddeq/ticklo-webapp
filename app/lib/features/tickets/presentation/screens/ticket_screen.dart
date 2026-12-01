import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:screen_brightness/screen_brightness.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/offline_banner.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:ticklo/features/tickets/presentation/widgets/ticket_qr_view.dart';

/// TKT-02..TKT-05: one ticket with its QR, from the saved copy (no internet
/// needed). The screen goes to full brightness while a QR is shown so the
/// gate scanner reads it quickly.
class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.ticketId});
  final String ticketId;

  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  bool _bright = false;

  @override
  void dispose() {
    if (_bright) unawaited(_resetBrightness());
    super.dispose();
  }

  Future<void> _resetBrightness() async {
    try {
      await ScreenBrightness.instance.resetApplicationScreenBrightness();
    } on Object {
      // Not supported on this device: nothing to undo.
    }
  }

  void _setBright(bool on) {
    if (on == _bright) return;
    _bright = on;
    unawaited(() async {
      try {
        on
            ? await ScreenBrightness.instance.setApplicationScreenBrightness(1)
            : await ScreenBrightness.instance.resetApplicationScreenBrightness();
      } on Object {
        // Not supported on this device: the QR still shows.
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(myTicketsProvider);
    final data = async.value;
    final ticket = data?.byId(widget.ticketId);

    // "Used at…" the moment the gate scans it (only while online).
    ref.listen(ticketLiveUpdatesProvider(widget.ticketId), (_, next) {
      final row = next.value;
      if (row != null) unawaited(ref.read(myTicketsProvider.notifier).applyLiveUpdate(widget.ticketId, row));
    });

    if (data == null && async.hasError) {
      return Scaffold(
        appBar: AppBar(),
        body: MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load this ticket',
          body: 'Connect to the internet once. After that it also opens without internet.',
          action: OutlinedButton(onPressed: () => ref.invalidate(myTicketsProvider), child: const Text('Try again')),
        ),
      );
    }
    if (data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (ticket == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const MessageView(
          icon: Icons.search_off,
          title: 'Ticket not found',
          body: 'It is not one of your tickets, or it was removed.',
        ),
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setBright(ticket.display == TicketDisplay.qr);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Ticket')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          if (data.isOffline) ...[
            const OfflineBanner(message: 'No internet. This QR is saved on your phone and still works at the gate.'),
            const SizedBox(height: 12),
          ],
          _TicketCard(ticket: ticket),
          _OrderTickets(data: data, ticket: ticket),
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket});
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final e = ticket.event;
    const headerText = TextStyle(color: Colors.white);

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: TickloColors.navy,
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.societyName, style: theme.textTheme.bodySmall?.copyWith(color: Colors.white70)),
                const SizedBox(height: 2),
                Text(e.name, style: theme.textTheme.headlineSmall?.merge(headerText)),
                const SizedBox(height: 10),
                _HeaderRow(icon: Icons.calendar_today_outlined, text: formatEventRange(e.startsAt, e.endsAt)),
                if (e.venue?.isNotEmpty == true) _HeaderRow(icon: Icons.place_outlined, text: e.venue!),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: TicketQrView(ticket: ticket)),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 24,
                  runSpacing: 12,
                  children: [
                    _Detail(label: 'Name', value: ticket.holderName ?? '-'),
                    _Detail(label: 'Ticket', value: ticket.ticketTypeName),
                    _Detail(label: 'Code', value: ticket.code, mono: true),
                  ],
                ),
                if (ticket.requiresStudentCard) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: const Color(0xFFFFF4E0), borderRadius: BorderRadius.circular(12)),
                    child: const Row(
                      children: [
                        Icon(Icons.badge_outlined, color: Color(0xFF8A5A00), size: 20),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Show your student card at the gate.',
                            style: TextStyle(color: Color(0xFF8A5A00)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Show this QR at the gate. It works without internet. '
                  '${ticket.isMultiUse ? 'It is scanned once at each session it opens' : 'Each ticket can be scanned only once'}'
                  ", so don't share it.",
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: Colors.white70),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _Detail extends StatelessWidget {
  const _Detail({required this.label, required this.value, this.mono = false});
  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        Text(value, style: theme.textTheme.titleSmall?.copyWith(fontFamily: mono ? 'monospace' : null)),
      ],
    );
  }
}

/// Other tickets bought in the same order: each friend gets their own QR.
class _OrderTickets extends StatelessWidget {
  const _OrderTickets({required this.data, required this.ticket});
  final MyTickets data;
  final Ticket ticket;

  @override
  Widget build(BuildContext context) {
    final orderId = ticket.orderId;
    if (orderId == null) return const SizedBox.shrink();
    final siblings = data.tickets.where((t) => t.orderId == orderId).toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (siblings.length < 2) return const SizedBox.shrink();
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tickets in this order', style: theme.textTheme.titleMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, s) in siblings.indexed)
                ChoiceChip(
                  label: Text('#${i + 1} ${s.ticketTypeName}'),
                  selected: s.id == ticket.id,
                  onSelected: s.id == ticket.id ? null : (_) => context.replace(AppRoutes.ticket(s.id)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Each ticket has its own QR. Send each friend their own ticket QR, each works once.',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
