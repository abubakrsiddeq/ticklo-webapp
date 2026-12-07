import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/payments_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/screens/reject_payment_screen.dart';

/// PAY-06 one payment (designs 92 and 93): the screenshot, what to compare it
/// with, then Approve or Reject. Orders still to check form a queue with
/// previous and next; approving moves on to the next one.
class PaymentReviewScreen extends ConsumerStatefulWidget {
  const PaymentReviewScreen({super.key, required this.society, required this.event, required this.orderId});
  final String society;
  final String event;
  final String orderId;

  @override
  ConsumerState<PaymentReviewScreen> createState() => _PaymentReviewScreenState();
}

class _PaymentReviewScreenState extends ConsumerState<PaymentReviewScreen> {
  late String _id = widget.orderId;
  bool _busy = false;

  /// Orders checked here, so the queue skips them before the list reloads.
  final _done = <String>{};
  int _checked = 0;

  void _refreshLists(String eventId) {
    ref
      ..invalidate(paymentsProvider((eventId: eventId, tab: PayTab.review)))
      ..invalidate(paymentsProvider((eventId: eventId, tab: PayTab.approved)))
      ..invalidate(paymentsProvider((eventId: eventId, tab: PayTab.rejected)))
      ..invalidate(paymentCountsProvider(eventId))
      ..invalidate(payOrderProvider((eventId: eventId, orderId: _id)))
      ..invalidate(eventHubProvider((society: widget.society, event: widget.event)))
      ..invalidate(orgHomeProvider(widget.society));
  }

  /// After a decision: the next order still to check, or the end of the queue.
  void _next(List<String> queue) {
    final rest = queue.where((x) => !_done.contains(x)).toList();
    if (rest.isEmpty) {
      setState(() => _id = '');
      return;
    }
    final i = queue.indexOf(_id);
    final after = [...queue.skip(i + 1), ...queue.take(i < 0 ? 0 : i)].where((x) => !_done.contains(x));
    setState(() => _id = after.isNotEmpty ? after.first : rest.first);
  }

  Future<void> _approve(Org org, OrgEvent e, PayOrder o, List<String> queue) async {
    final messenger = ScaffoldMessenger.of(context);
    if (o.isDuplicate) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Approve anyway?'),
          content: Text(
            '${o.refCode} is flagged as a possible duplicate. Approve only if the money really reached you.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Back')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Approve anyway')),
          ],
        ),
      );
      if (ok != true) return;
    }
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      final res = await ref.read(orgActionsProvider).run('orders.approve', [org.slug, o.id]);
      unawaited(HapticFeedback.mediumImpact());
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Approved, tickets sent.')));
      _done.add(o.id);
      _checked++;
      _refreshLists(e.id);
      if (queue.contains(o.id)) _next(queue);
    } on Object catch (err) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(err))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reject(Org org, OrgEvent e, PayOrder o, List<String> queue) async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => RejectPaymentScreen(orgSlug: org.slug, order: o),
      ),
    );
    if (done != true || !mounted) return;
    _done.add(o.id);
    _checked++;
    _refreshLists(e.id);
    if (queue.contains(o.id)) _next(queue);
  }

  @override
  Widget build(BuildContext context) {
    final ev = ref.watch(orgEventProvider((society: widget.society, event: widget.event)));
    final data = ev.value;
    if (data == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Payment', center: true),
        body: ev.hasError
            ? MessageView(icon: Icons.error_outline, title: 'Could not open this payment', body: actionError(ev.error!))
            : const SkeletonList(),
      );
    }
    final e = data.event;
    final reviewList = ref.watch(paymentsProvider((eventId: e.id, tab: PayTab.review))).value;
    final queue = [for (final o in reviewList ?? const <PayOrder>[]) o.id];

    if (_id.isEmpty) return _AllChecked(checked: _checked, onBack: () => context.pop());

    PayOrder? order;
    for (final o in reviewList ?? const <PayOrder>[]) {
      if (o.id == _id) order = o;
    }
    final single = order == null ? ref.watch(payOrderProvider((eventId: e.id, orderId: _id))) : null;
    order ??= single?.value;

    final pos = queue.indexOf(_id);
    final inQueue = pos >= 0 && !_done.contains(_id);
    final o = order;

    return Scaffold(
      appBar: TAppBar(
        title: inQueue ? '${pos + 1} of ${queue.length} to check' : 'Order ${o?.refCode ?? ''}',
        subtitle: inQueue ? 'Order ${o?.refCode ?? ''}' : null,
        center: true,
        actions: [
          if (inQueue) ...[
            CircleIconButton(
              icon: Icons.chevron_left,
              tooltip: 'Previous',
              onPressed: pos > 0 ? () => setState(() => _id = queue[pos - 1]) : null,
            ),
            const SizedBox(width: 6),
            CircleIconButton(
              icon: Icons.chevron_right,
              tooltip: 'Next',
              onPressed: pos < queue.length - 1 ? () => setState(() => _id = queue[pos + 1]) : null,
            ),
          ],
        ],
      ),
      body: o == null
          ? (single?.hasError ?? false)
                ? MessageView(
                    icon: Icons.error_outline,
                    title: 'Could not load this order',
                    body: actionError(single!.error!),
                  )
                : (single?.isLoading ?? reviewList == null)
                ? const Padding(padding: EdgeInsets.all(20), child: SkeletonList(tall: true))
                : const MessageView(icon: Icons.search_off, title: 'Order not found')
          : _OrderBody(
              key: ValueKey(o.id),
              org: data.org,
              event: e,
              order: o,
              onOpenOrder: (id) => setState(() => _id = id),
            ),
      bottomNavigationBar: o == null || !o.toCheck || _done.contains(o.id)
          ? null
          : BottomActionBar(
              child: Row(
                children: [
                  Expanded(
                    child: o.isDuplicate
                        ? FilledButton(
                            style: FilledButton.styleFrom(backgroundColor: context.tokens.danger),
                            onPressed: _busy ? null : () => _reject(data.org, e, o, queue),
                            child: const Text('Reject duplicate'),
                          )
                        : FilledButton.tonal(
                            style: FilledButton.styleFrom(
                              backgroundColor: context.tokens.dangerContainer,
                              foregroundColor: context.tokens.danger,
                            ),
                            onPressed: _busy ? null : () => _reject(data.org, e, o, queue),
                            child: const Text('Reject'),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: o.isDuplicate
                        ? FilledButton.tonal(
                            onPressed: _busy ? null : () => _approve(data.org, e, o, queue),
                            child: const Text('Approve anyway'),
                          )
                        : FilledButton(
                            onPressed: _busy ? null : () => _approve(data.org, e, o, queue),
                            child: Text(
                              _busy ? 'Approving…' : (inQueue && queue.length > 1 ? 'Approve & next' : 'Approve'),
                            ),
                          ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _OrderBody extends ConsumerWidget {
  const _OrderBody({super.key, required this.org, required this.event, required this.order, required this.onOpenOrder});
  final Org org;
  final OrgEvent event;
  final PayOrder order;
  final ValueChanged<String> onOpenOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final p = o.proof;
    final t = context.tokens;
    final images = p != null && (p.hasScreenshot || p.hasCard)
        ? ref.watch(proofImagesProvider((org: org.slug, proofId: p.id)))
        : null;
    final dups = p != null && p.isDuplicate
        ? ref.watch(duplicatesProvider((eventId: event.id, ids: p.duplicateOrderIds.join(','))))
        : null;

    Widget row(String label, String value, {bool mono = false, Color? color, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(label, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
          ),
          Expanded(
            child: SelectableText(
              value,
              textAlign: TextAlign.right,
              style: mono
                  ? monoStyle(size: 15, color: color ?? context.colors.onSurface)
                  : context.text.bodyMedium?.copyWith(
                      color: color,
                      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
                    ),
            ),
          ),
        ],
      ),
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        if (p != null && p.isDuplicate && o.toCheck) ...[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: t.danger, borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: Colors.white),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Possible duplicate proof',
                        style: context.text.titleMedium?.copyWith(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'This order used ${p.duplicateWhy.isEmpty ? 'the same proof' : p.duplicateWhy} as '
                  '${p.duplicateOrderIds.length == 1 ? 'another order' : '${p.duplicateOrderIds.length} other orders'}. '
                  'Check your account before you approve.',
                  style: context.text.bodyMedium?.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text('Matching orders', style: context.text.titleSmall),
          const SizedBox(height: 8),
          for (final d in dups?.value ?? const <DuplicateMatch>[]) ...[
            TCard(
              borderColor: d.status == 'approved' ? t.danger.withValues(alpha: 0.4) : null,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Order ${d.refCode}', style: monoStyle(size: 15, color: context.colors.onSurface)),
                        const SizedBox(height: 2),
                        Text(
                          '${d.buyerName} · ${_statusWord(d.status)} · ${formatPkr(d.totalPaisa, freeLabel: 'Free')}'
                          '${d.sameEvent ? '' : ' · another event'}',
                          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  if (d.sameEvent)
                    FilledButton.tonal(
                      style: FilledButton.styleFrom(minimumSize: const Size(64, 38)),
                      onPressed: () => onOpenOrder(d.id),
                      child: const Text('Open'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if ((dups?.value?.length ?? 0) < p.duplicateOrderIds.length && !(dups?.isLoading ?? true))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Some matches belong to another society, so only TickLO can see them.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            ),
          const SizedBox(height: 8),
        ],
        if (p != null && p.hasScreenshot) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: t.night, borderRadius: BorderRadius.circular(24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.accountLabel != null ? '${p.accountLabel} receipt' : 'Payment screenshot',
                        style: context.text.labelLarge?.copyWith(color: t.onNight),
                      ),
                    ),
                    if (images?.value?.screenshot != null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: t.night,
                          minimumSize: const Size(0, 34),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                        ),
                        onPressed: () => showProofImage(context, images!.value!.screenshot!, 'Payment screenshot'),
                        icon: const Icon(Icons.zoom_in, size: 18),
                        label: const Text('Zoom'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 180, maxHeight: 420),
                    child: switch (images) {
                      AsyncValue(value: (screenshot: final String url, card: _)) => GestureDetector(
                        onTap: () => showProofImage(context, url, 'Payment screenshot'),
                        // Private image: memory only, never written to the phone (SECURITY.md).
                        child: Image.network(
                          url,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          loadingBuilder: (_, child, progress) => progress == null
                              ? child
                              : const SizedBox(height: 240, child: Center(child: CircularProgressIndicator())),
                          errorBuilder: (_, _, _) => const _ImageMissing(),
                        ),
                      ),
                      AsyncValue(hasError: true) => const _ImageMissing(),
                      _ => const SkeletonBox(height: 240),
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ] else if (p != null) ...[
          const TCard(child: Text('No screenshot (free ticket).')),
          const SizedBox(height: 14),
        ],
        TCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Expected amount',
                      style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ),
                  Text(
                    formatPkr(o.totalPaisa, freeLabel: 'Free'),
                    style: context.text.headlineSmall?.copyWith(color: t.success, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Divider(color: context.colors.outlineVariant.withValues(alpha: 0.6)),
              row('Reference code', o.refCode, mono: true),
              if (p != null) ...[
                row('Transaction ID', p.transactionId ?? '-', mono: true, color: p.isDuplicate ? t.danger : null),
                row('Sender name', p.senderName ?? '-', bold: true),
                row('Paid into', p.accountLabel == null ? '-' : '${p.accountLabel} (${_last4(p.accountNumber)})'),
                row('Uploaded at', formatShortDateTime(p.createdAt)),
              ] else
                row(
                  'Booked',
                  '${formatShortDateTime(o.createdAt)}'
                      '${o.holdExpiresAt != null ? '\nHold until ${formatShortDateTime(o.holdExpiresAt!)}' : ''}',
                ),
              row('Tickets', '${o.itemsLabel}${o.promoCode != null ? ' (${o.promoCode})' : ''}'),
              if (o.discountPaisa > 0)
                row(
                  'Discount',
                  '-${formatPkr(o.discountPaisa)}${o.promoCode != null
                      ? ' (${o.promoCode})'
                      : o.sellerName != null
                      ? ' (ambassador)'
                      : ''}',
                ),
              if (o.teamName != null)
                row(
                  'Team',
                  '${o.teamName} · ${o.teamSession ?? ''} (${o.teamMembers ?? 1} ${o.teamMembers == 1 ? 'member' : 'members'})',
                ),
              if (o.sellerName != null)
                row(
                  'Ambassador',
                  '${o.sellerName} · ${o.sellerCode ?? ''} (${o.referralSource == 'code' ? 'code' : 'link'})',
                ),
              row(
                'Buyer',
                '${o.buyerName}\n${formatPhone(o.buyerPhone)}${o.buyerEmail != null ? '\n${o.buyerEmail}' : ''}',
              ),
              if (o.status == 'rejected' && (o.rejectReason?.isNotEmpty ?? false))
                row('Reject reason', o.rejectReason!, color: t.danger),
              if (!o.toCheck) row('Status', _statusWord(o.status), bold: true),
            ],
          ),
        ),
        if (p != null && p.hasCard) ...[
          const SizedBox(height: 14),
          TCard(
            onTap: images?.value?.card == null
                ? null
                : () => showProofImage(context, images!.value!.card!, 'Student card'),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: images?.value?.card == null
                        ? ColoredBox(color: t.surfaceLow, child: const Icon(Icons.badge_outlined))
                        : Image.network(
                            images!.value!.card!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.badge_outlined),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Student card attached', style: context.text.titleSmall),
                      Text(
                        'Tap to see it full size',
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.verified_outlined, color: t.success),
              ],
            ),
          ),
        ] else if (o.requiresStudentCard && o.toCheck) ...[
          const SizedBox(height: 14),
          const TCard(child: Text('This ticket needs a student card, but none is attached. Check it at the gate.')),
        ],
        const SizedBox(height: 14),
        Text(
          'Compare the amount, the reference code and the name with your own account before approving.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
      ],
    );
  }

  static String _last4(String? n) {
    if (n == null || n.isEmpty) return '-';
    final d = n.replaceAll(RegExp(r'\s'), '');
    return d.length <= 4 ? d : d.substring(d.length - 4);
  }
}

String _statusWord(String s) => switch (s) {
  'under_review' => 'In review',
  'approved' => 'Approved',
  'rejected' => 'Rejected',
  'awaiting_payment' => 'Awaiting payment',
  'cancelled' => 'Cancelled',
  'expired' => 'Expired',
  _ => s,
};

class _ImageMissing extends StatelessWidget {
  const _ImageMissing();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 180,
    child: Center(
      child: Text(
        'Could not load the image. Pull to try again.',
        style: context.text.bodySmall?.copyWith(color: context.tokens.onNight),
      ),
    ),
  );
}

/// Full-screen pinch-to-zoom view of a private image (not saved on the phone).
Future<void> showProofImage(BuildContext context, String url, String title) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    fullscreenDialog: true,
    builder: (c) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(title)),
      body: InteractiveViewer(
        maxScale: 6,
        child: Center(child: Image.network(url, fit: BoxFit.contain)),
      ),
    ),
  ),
);

class _AllChecked extends StatelessWidget {
  const _AllChecked({required this.checked, required this.onBack});
  final int checked;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const TAppBar(title: 'Payments', center: true),
      body: MessageView(
        icon: Icons.task_alt,
        title: 'All checked',
        body: checked > 0
            ? 'You checked $checked payment${checked == 1 ? '' : 's'}. New screenshots show up in Payments.'
            : 'Nothing is waiting right now.',
        action: FilledButton(onPressed: onBack, child: const Text('Back to payments')),
      ),
    );
  }
}
