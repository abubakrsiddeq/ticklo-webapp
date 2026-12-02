import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/core/widgets/timeline_step.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';
import 'package:ticklo/features/booking/presentation/widgets/hold_timer.dart';
import 'package:ticklo/features/booking/presentation/widgets/payment_account_card.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// Checkout and order status (PAY-03..PAY-08): pay the society, then
/// "Review mein hai", approved (or "You're in!" for free tickets), rejected
/// with the reason, or expired.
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
  DateTime _checkedAt = DateTime.now();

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
    setState(() => _checkedAt = DateTime.now());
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
    return switch (order) {
      AsyncData(:final value) when value == null => const Scaffold(
        appBar: TAppBar(title: 'Your booking'),
        body: MessageView(icon: Icons.block, title: 'Order not found', body: 'It is not one of your bookings.'),
      ),
      AsyncData(:final value) => _view(value!),
      AsyncError() => Scaffold(
        appBar: const TAppBar(title: 'Your booking'),
        body: MessageView(
          icon: Icons.wifi_off_outlined,
          title: 'Could not load your booking',
          body: 'Check your internet and try again.',
          action: FilledButton(onPressed: _reload, child: const Text('Try again')),
        ),
      ),
      _ => const Scaffold(body: Center(child: CircularProgressIndicator())),
    };
  }

  Widget _view(CheckoutOrder o) {
    final now = DateTime.now();
    final status = o.effectiveStatus(now);
    final free = !o.isPaid && status == 'approved';
    final title = switch (status) {
      'awaiting_payment' => 'Pay ${o.societyName}',
      'approved' => free ? '' : 'Order approved',
      'rejected' => 'Payment not approved',
      'expired' => 'Hold ended',
      'cancelled' => 'Booking cancelled',
      _ => 'Order status',
    };
    final body = switch (status) {
      'awaiting_payment' => _pay(o),
      'under_review' => _review(o),
      'approved' => free ? _free(o) : _approved(o),
      'rejected' => _rejected(o, now),
      'expired' => _expired(o),
      _ => MessageView(icon: Icons.cancel_outlined, title: 'This booking was cancelled', body: o.itemsSummary),
    };
    final bottom = switch (status) {
      'awaiting_payment' when o.isPaid => BottomActionBar(
        child: FilledButton.icon(
          onPressed: () => context.push(AppRoutes.uploadProof(o.id)).then((_) => _reload()),
          icon: const Icon(Icons.upload_rounded),
          label: const Text('Upload screenshot'),
        ),
      ),
      'under_review' => BottomActionBar(
        below: Text(
          'Last checked ${_ago(_checkedAt)}',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        child: FilledButton.icon(
          onPressed: _reload,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Check status now'),
        ),
      ),
      'approved' => BottomActionBar(
        below: free
            ? null
            : OutlinedButton.icon(
                onPressed: () => context.push(AppRoutes.orderDecisions(o.id)),
                icon: const Icon(Icons.history_rounded),
                label: const Text('Decisions on this order'),
              ),
        child: FilledButton.icon(
          onPressed: () {
            ref.invalidate(myTicketsProvider);
            context.go(AppRoutes.tickets);
          },
          icon: const Icon(Icons.confirmation_number_outlined),
          label: Text(free ? 'Open my tickets' : 'Open tickets'),
        ),
      ),
      'rejected' when o.canUpload(now) => BottomActionBar(
        child: FilledButton.icon(
          onPressed: () => context.push(AppRoutes.uploadProof(o.id)).then((_) => _reload()),
          icon: const Icon(Icons.upload_rounded),
          label: const Text('Upload a new screenshot'),
        ),
      ),
      _ => null,
    };
    return Scaffold(
      appBar: free
          ? const TAppBar(closeIcon: true, border: false)
          : TAppBar(
              title: title,
              subtitle: status == 'awaiting_payment' ? null : 'Ref ${o.refCode}',
              center: status == 'awaiting_payment',
              actions: [if (status != 'awaiting_payment') StatusChip(status: status)],
            ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await ref.read(checkoutOrderProvider(widget.orderId).future);
        },
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          child: KeyedSubtree(key: ValueKey(status), child: body),
        ),
      ),
      bottomNavigationBar: bottom,
    );
  }

  String _ago(DateTime t) {
    final s = DateTime.now().difference(t).inSeconds;
    return s < 20 ? 'just now' : (s < 90 ? 'a minute ago' : '${s ~/ 60} minutes ago');
  }

  // ------------------------------------------------------------ awaiting payment

  Widget _pay(CheckoutOrder o) {
    final now = DateTime.now();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        if (widget.existing) ...[
          const InfoBanner(
            tone: PillTone.warning,
            icon: Icons.info_outline,
            title: 'You already have a booking for this event',
            body: 'Finish paying for it, or cancel it below to book something else.',
          ),
          const SizedBox(height: 12),
        ],
        TCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              if (o.holdExpiresAt != null) HoldRing(until: o.holdExpiresAt!, onExpired: _reload, size: 104),
              const SizedBox(height: 12),
              Text('Amount to pay', style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(formatPkr(o.totalPaisa), style: context.text.displayMedium),
                  const SizedBox(width: 8),
                  CopyChip(value: (o.totalPaisa / 100).round().toString()),
                ],
              ),
              if (o.discountPaisa > 0)
                Text(
                  'Includes ${formatPkr(o.discountPaisa)} discount',
                  style: context.text.bodySmall?.copyWith(color: context.colors.primary),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.tokens.successContainer.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.colors.primary.withValues(alpha: 0.3)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Reference code', style: context.text.labelMedium),
                        Text(o.refCode, style: monoStyle(size: 22, weight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  CopyChip(value: o.refCode, label: 'Copy code', filled: true),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Write this code in the remarks of your transfer so the society matches it fast.',
                style: context.text.bodySmall?.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('3 quick steps', style: context.text.titleSmall),
              const SizedBox(height: 10),
              for (final (i, s) in [
                'Copy the account number and the reference ${o.refCode}.',
                'Send ${formatPkr(o.totalPaisa)} in your banking or wallet app.',
                'Come back here and upload your screenshot.',
              ].indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CircleAvatar(
                        radius: 11,
                        backgroundColor: context.tokens.successContainer,
                        child: Text('${i + 1}', style: context.text.labelSmall),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(s, style: context.text.bodySmall?.copyWith(fontSize: 13))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text('Society accounts', style: context.text.headlineSmall)),
            Text('Verified', style: context.text.labelMedium?.copyWith(color: context.colors.primary)),
          ],
        ),
        const SizedBox(height: 10),
        const InfoBanner(
          tone: PillTone.warning,
          icon: Icons.shield_outlined,
          title: 'Pay only into these accounts',
          body: 'Never pay a personal number that is not listed here.',
        ),
        const SizedBox(height: 10),
        if (o.accounts.isEmpty)
          Text(
            'The society has not added an account yet. Contact them before paying.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.error),
          ),
        for (final a in o.accounts) ...[PaymentAccountCard(account: a), const SizedBox(height: 10)],
        if (o.canCancel(now))
          TextButton(
            onPressed: _cancelling ? null : () => _cancel(o),
            child: Text(_cancelling ? 'Cancelling…' : 'Cancel booking'),
          ),
      ],
    );
  }

  // ------------------------------------------------------------ under review

  Widget _review(CheckoutOrder o) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: context.tokens.warningContainer, shape: BoxShape.circle),
                    child: Icon(Icons.hourglass_top_rounded, color: context.tokens.warning),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Review mein hai', style: context.text.headlineSmall)),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Your seats are safely held. ${o.societyName} is matching your screenshot with their account.',
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: context.tokens.surfaceLow, borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    Icon(Icons.sync_rounded, size: 18, color: context.colors.primary),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('We check again automatically')),
                    Text('Usually 1 to 4 hrs', style: context.text.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What happens next', style: context.text.titleMedium),
              const SizedBox(height: 14),
              TimelineStep(title: 'Booked', body: o.itemsSummary, state: TimelineState.done),
              const TimelineStep(
                title: 'Proof uploaded',
                body: 'Your screenshot reached the society.',
                state: TimelineState.done,
              ),
              const TimelineStep(
                title: 'Society checks',
                body: 'We tell you as soon as they decide.',
                state: TimelineState.current,
                trailing: 'In progress',
              ),
              const TimelineStep(
                title: 'Tickets ready',
                body: 'Your offline QR passes open in the Tickets tab.',
                state: TimelineState.next,
                trailing: 'Next',
                last: true,
                icon: Icons.qr_code_2_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _eventCard(o),
        const SizedBox(height: 12),
        _helpCard(o),
      ],
    );
  }

  Widget _eventCard(CheckoutOrder o) => TCard(
    onTap: () => context.push(AppRoutes.eventDetails(o.eventId)),
    child: Row(
      children: [
        Icon(Icons.event_outlined, color: context.colors.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(o.eventName, style: context.text.titleSmall),
              Text(
                '${o.societyName} · ${o.ticketCount} ticket${o.ticketCount == 1 ? '' : 's'}',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              if (o.isPaid)
                Text(formatPkr(o.totalPaisa), style: context.text.labelMedium?.copyWith(color: context.colors.primary)),
            ],
          ),
        ),
        const Icon(Icons.chevron_right),
      ],
    ),
  );

  Widget _helpCard(CheckoutOrder o) {
    final reports = ref.watch(orderReportsProvider(o.id)).value ?? const [];
    final open = reports.where((r) => r.isOpen).firstOrNull;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: context.tokens.infoContainer, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline, size: 20, color: context.tokens.info),
              const SizedBox(width: 8),
              Text('Taking longer than expected?', style: context.text.titleSmall),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            open != null
                ? 'You reported this order on ${formatShortDateTime(open.createdAt)}. TickLO is looking into it.'
                : 'Most societies check transfers within 4 hours, or up to 24 hours on busy days. You do not need to '
                      'upload again. After 24 hours you can report a problem so the TickLO team can step in.',
            style: context.text.bodySmall?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                onPressed: () => context.push(AppRoutes.orderDecisions(o.id)),
                icon: const Icon(Icons.history_rounded, size: 18),
                label: const Text('Decisions on this order'),
              ),
              if (open == null)
                TextButton(
                  onPressed: () => context.push(AppRoutes.reportProblem(o.id)).then((_) {
                    ref.invalidate(orderReportsProvider(o.id));
                  }),
                  child: const Text('Report a problem'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ approved

  List<Ticket> _ticketsOf(CheckoutOrder o) =>
      (ref.watch(myTicketsProvider).value?.tickets ?? const []).where((t) => t.orderId == o.id).toList();

  Widget _approved(CheckoutOrder o) {
    final tickets = _ticketsOf(o);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: context.tokens.successContainer, borderRadius: BorderRadius.circular(22)),
          child: Column(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: context.colors.primary,
                child: Icon(Icons.celebration_rounded, color: context.colors.onPrimary),
              ),
              const SizedBox(height: 12),
              Text('You are going!', style: context.text.headlineMedium),
              const SizedBox(height: 6),
              Text(
                '${o.societyName} confirmed your ${formatPkr(o.totalPaisa)} transfer. '
                '${tickets.length == 1 ? 'Your ticket is' : 'Your tickets are'} ready and saved offline on your phone.',
                textAlign: TextAlign.center,
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 10),
              const Pill(
                'QR codes work without internet at the gate',
                tone: PillTone.outline,
                icon: Icons.wifi_off_rounded,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _eventCard(o),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(child: Text('Your tickets (${tickets.length})', style: context.text.headlineSmall)),
            Text('Tap to enlarge QR', style: context.text.bodySmall),
          ],
        ),
        const SizedBox(height: 10),
        if (tickets.isEmpty)
          Text(
            'Your tickets are on their way. Pull down to refresh.',
            style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        for (final (i, t) in tickets.indexed) ...[_ticketTile(t, i + 1, tickets.length), const SizedBox(height: 10)],
      ],
    );
  }

  Widget _ticketTile(Ticket t, int n, int of) => TCard(
    padding: EdgeInsets.zero,
    onTap: () => context.push(AppRoutes.ticket(t.id)),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pill(t.ticketTypeName, tone: PillTone.success, dense: true),
                    const SizedBox(height: 6),
                    Text(t.holderName ?? 'Ticket $n', style: context.text.titleMedium),
                    if (t.requiresStudentCard)
                      Text(
                        'Student card required at gate',
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    Text('#${t.code}', style: monoStyle(size: 13, color: context.colors.onSurfaceVariant)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: context.colors.outlineVariant),
                ),
                child: t.qrToken == null
                    ? const SizedBox(width: 56, height: 56, child: Icon(Icons.qr_code_2_rounded, size: 40))
                    : QrImageView(data: t.qrToken!, size: 56, padding: EdgeInsets.zero, backgroundColor: Colors.white),
              ),
            ],
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            children: [
              Text('Ticket $n of $of', style: context.text.bodySmall),
              const Spacer(),
              Text('Ready to scan', style: context.text.labelSmall?.copyWith(color: context.colors.primary)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _free(CheckoutOrder o) {
    final tickets = _ticketsOf(o);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 28),
      children: [
        Center(
          child: Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: context.tokens.successContainer, shape: BoxShape.circle),
            child: Icon(Icons.check_circle_rounded, size: 46, color: context.colors.primary),
          ),
        ),
        const SizedBox(height: 18),
        Text("You're in!", style: context.text.displaySmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'Your free tickets for ${o.eventName} are confirmed and saved offline on this phone.',
          textAlign: TextAlign.center,
          style: context.text.bodyLarge?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        for (final t in tickets) ...[
          TCard(
            color: context.tokens.surfaceLow,
            onTap: () => context.push(AppRoutes.ticket(t.id)),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.tokens.successContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.qr_code_2_rounded),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.holderName ?? t.ticketTypeName, style: context.text.titleSmall),
                      Text(
                        '${t.ticketTypeName} · ${formatShortDateTime(t.event.startsAt)}',
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const Pill('Ready', tone: PillTone.success, dense: true),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  // ------------------------------------------------------------ rejected / expired

  Widget _rejected(CheckoutOrder o, DateTime now) {
    final reason = o.rejectReason ?? o.lastProof?.rejectReason ?? 'No reason given.';
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        InfoBanner(
          tone: PillTone.danger,
          icon: Icons.cancel_outlined,
          title: 'Reason from ${o.societyName}',
          body: reason,
        ),
        const SizedBox(height: 12),
        if (!o.canRetry(now))
          const InfoBanner(
            icon: Icons.info_outline,
            title: 'Ticket sale is closed',
            body: 'A new screenshot cannot be uploaded for this event. Report a problem if you already paid.',
          )
        else
          const InfoBanner(
            icon: Icons.lightbulb_outline,
            title: 'Fix it and upload again',
            body: 'Make sure the screenshot shows the amount, the date, the transaction ID and the reference code.',
          ),
        const SizedBox(height: 12),
        _eventCard(o),
        const SizedBox(height: 12),
        _helpCard(o),
      ],
    );
  }

  Widget _expired(CheckoutOrder o) => MessageView(
    icon: Icons.timer_off_outlined,
    danger: true,
    title: 'Your hold ended and the tickets went back on sale',
    body:
        'Reference ${o.refCode} has expired. If you already transferred money, contact ${o.societyName} with your '
        'receipt, or book again and upload the same screenshot.',
    action: FilledButton(
      onPressed: () => context.pushReplacement(AppRoutes.book(o.eventId)),
      child: const Text('Book again'),
    ),
  );
}
