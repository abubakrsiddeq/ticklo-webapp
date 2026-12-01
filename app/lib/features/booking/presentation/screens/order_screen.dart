import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';
import 'package:ticklo/features/booking/presentation/widgets/copy_row.dart';
import 'package:ticklo/features/booking/presentation/widgets/hold_timer.dart';
import 'package:ticklo/features/booking/presentation/widgets/payment_account_card.dart';
import 'package:ticklo/features/booking/presentation/widgets/proof_form.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// Checkout and order status in one screen (PAY-03..PAY-08): how to pay and
/// the upload form while waiting for payment, then "Review mein hai",
/// approved, rejected (with the reason and a new upload when allowed) or expired.
class OrderScreen extends ConsumerStatefulWidget {
  const OrderScreen({super.key, required this.orderId, this.existing = false});
  final String orderId;

  /// create_order found a booking already in progress for this event.
  final bool existing;

  @override
  ConsumerState<OrderScreen> createState() => _OrderScreenState();
}

class _OrderScreenState extends ConsumerState<OrderScreen> {
  Timer? _poll;
  bool _cancelling = false;

  @override
  void initState() {
    super.initState();
    // While the organizer reviews, check for a decision every 30 seconds (like the web).
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      final o = ref.read(checkoutOrderProvider(widget.orderId)).value;
      if (o != null && o.effectiveStatus(DateTime.now()) == 'under_review') _reload();
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  void _reload() {
    ref
      ..invalidate(checkoutOrderProvider(widget.orderId))
      ..invalidate(myTicketsProvider);
  }

  Future<void> _cancel(CheckoutOrder o) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel this booking?'),
        content: const Text('The tickets go back on sale. You can book again right away.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep it')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Cancel booking')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await ref.read(bookingRepositoryProvider).cancel(o.id);
      if (!mounted) return;
      ref.invalidate(myTicketsProvider);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Booking cancelled')));
      context.pop();
    } on BookingFailure catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = ref.watch(checkoutOrderProvider(widget.orderId));
    return Scaffold(
      appBar: AppBar(title: const Text('Your booking')),
      body: switch (order) {
        AsyncData(:final value) when value == null => const MessageView(
          icon: Icons.block,
          title: 'Order not found',
          body: 'It is not one of your bookings.',
        ),
        AsyncData(:final value) => RefreshIndicator(
          onRefresh: () async {
            _reload();
            await ref.read(checkoutOrderProvider(widget.orderId).future);
          },
          child: _body(value!),
        ),
        AsyncError() => MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load your booking',
          body: 'Check your internet and try again.',
          action: OutlinedButton(onPressed: _reload, child: const Text('Try again')),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _body(CheckoutOrder o) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final status = o.effectiveStatus(now);
    final muted = theme.colorScheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
      children: [
        Text('${o.eventName} · ${o.societyName}', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(switch (status) {
                'awaiting_payment' => 'Complete your payment',
                'under_review' => 'Review mein hai',
                'approved' => 'Your tickets are ready!',
                'rejected' => 'Payment not approved',
                'expired' => 'Hold expired',
                _ => status,
              }, style: theme.textTheme.headlineSmall),
            ),
            StatusChip(status: status),
          ],
        ),
        Text(formatEventRange(o.eventStartsAt, o.eventEndsAt), style: theme.textTheme.bodySmall),
        const SizedBox(height: 16),
        if (widget.existing && status == 'awaiting_payment') ...[
          const ErrorBox(
            message:
                'You already have a booking in progress for this event. Finish paying for it, or cancel it below to book something else.',
          ),
          const SizedBox(height: 12),
        ],
        ...switch (status) {
          'under_review' => [
            const _Info(
              icon: Icons.hourglass_top,
              text:
                  'Your payment is with the organizer for review. Your tickets stay reserved until they decide. '
                  "We'll email you, and your tickets appear in My tickets once approved.",
            ),
            if (o.lastProof?.status == 'pending') ...[
              const SizedBox(height: 8),
              Text('Reference ${o.refCode}', style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            ],
          ],
          'approved' => [
            const _Info(
              icon: Icons.check_circle_outline,
              text: 'Payment approved. Your tickets with QR codes are in My tickets.',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () {
                ref.invalidate(myTicketsProvider);
                context.go(AppRoutes.tickets);
              },
              icon: const Icon(Icons.confirmation_number_outlined),
              label: const Text('Open My tickets'),
            ),
          ],
          'expired' => [
            _Info(
              icon: Icons.timer_off_outlined,
              text:
                  "We didn't receive a payment screenshot within 60 minutes, so the tickets went back on sale "
                  '(order ${o.refCode}). If you already sent money, book again and upload the same screenshot.',
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.pushReplacement(AppRoutes.book(o.eventId)),
              child: const Text('Book again'),
            ),
          ],
          'rejected' => [
            ErrorBox(
              message: 'Reason from the organizer: ${o.rejectReason ?? o.lastProof?.rejectReason ?? 'Not given'}',
            ),
            if (!o.canRetry(now)) ...[
              const SizedBox(height: 12),
              const _Info(
                icon: Icons.info_outline,
                text: 'Ticket sale for this event is closed, so a new screenshot cannot be uploaded.',
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    unawaited(launchUrl(Env.site('/checkout/${o.id}/status'), mode: LaunchMode.externalApplication)),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Report a problem on the website'),
              ),
            ],
            const SizedBox(height: 12),
          ],
          _ => const <Widget>[],
        },
        if (status == 'awaiting_payment' && o.holdExpiresAt != null) ...[
          HoldTimer(until: o.holdExpiresAt!, onExpired: _reload),
          const SizedBox(height: 16),
        ],
        if (o.canUpload(now)) ..._payAndUpload(o),
        if (o.canCancel(now)) ...[
          const SizedBox(height: 16),
          Center(
            child: TextButton(
              onPressed: _cancelling ? null : () => _cancel(o),
              child: Text(_cancelling ? 'Cancelling…' : 'Cancel this booking'),
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _payAndUpload(CheckoutOrder o) {
    final theme = Theme.of(context);
    return [
      Text('1. Send ${o.isPaid ? 'the payment' : 'your details'}', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: TickloColors.navy, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Total amount', style: TextStyle(color: Colors.white70)),
            Text(
              formatPkr(o.totalPaisa, freeLabel: 'Free'),
              style: theme.textTheme.headlineMedium?.copyWith(color: Colors.white),
            ),
            Text(
              '${o.ticketCount} ticket${o.ticketCount == 1 ? '' : 's'}: ${o.itemsSummary}',
              style: const TextStyle(color: Colors.white70),
            ),
            if (o.discountPaisa > 0)
              Text(
                'Discount applied: -${formatPkr(o.discountPaisa)}',
                style: const TextStyle(color: TickloColors.greenLight, fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 10),
        decoration: BoxDecoration(
          color: TickloColors.green.withValues(alpha: 0.08),
          border: Border.all(color: TickloColors.green, width: 2),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CopyRow(label: 'Reference code', value: o.refCode),
            if (o.isPaid)
              Text.rich(
                TextSpan(
                  text: 'Transfer ke remarks mein reference code likhein: ',
                  children: [
                    TextSpan(
                      text: o.refCode,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (o.isPaid) ...[
        const SizedBox(height: 12),
        if (o.accounts.isEmpty)
          const ErrorBox(message: 'The organizer has not added payment accounts. Please contact the society.')
        else
          for (final a in o.accounts) ...[PaymentAccountCard(account: a), const SizedBox(height: 10)],
      ],
      if (o.requiresStudentCard) ...[
        const SizedBox(height: 4),
        const _Info(
          icon: Icons.badge_outlined,
          text: 'You must upload your student card photo and show the card at the gate.',
        ),
      ],
      const SizedBox(height: 20),
      Text(
        '2. Upload ${o.isPaid ? 'the payment screenshot' : 'your student card'}',
        style: theme.textTheme.titleMedium,
      ),
      const SizedBox(height: 10),
      ProofForm(
        order: o,
        onSent: (duplicate) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                duplicate
                    ? 'Sent. This screenshot looks like one already used, so the organizer will check it carefully.'
                    : 'Sent! The organizer will review your payment.',
              ),
            ),
          );
          _reload();
        },
      ),
    ];
  }
}

class _Info extends StatelessWidget {
  const _Info({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}
