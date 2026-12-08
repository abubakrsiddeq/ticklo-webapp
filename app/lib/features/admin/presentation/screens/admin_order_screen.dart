import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/status_chip.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_review_screen.dart' show showProofImage;
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';
import 'package:url_launcher/url_launcher.dart';

/// ADM-03 / ADM-04 One order (design 116): buyer, payment proofs with
/// duplicate warnings, tickets and their scans, disputes and the full audit
/// trail, with everything the website lets an admin do to it.
class AdminOrderScreen extends ConsumerWidget {
  const AdminOrderScreen({super.key, required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminGate(
    title: 'Order',
    builder: (context) {
      final async = ref.watch(adminOrderProvider(orderId));
      final o = async.value;
      return Scaffold(
        appBar: TAppBar(title: o == null ? 'Order' : 'TL-${o.row.refCode}', subtitle: o?.eventName, center: true),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminOrderProvider(orderId));
            await ref.read(adminOrderProvider(orderId).future);
          },
          builder: (o) => o == null
              ? const MessageView(
                  icon: Icons.search_off,
                  title: 'Order not found',
                  body: 'It may have been deleted with its event.',
                )
              : _OrderBody(order: o),
        ),
      );
    },
  );
}

List<ProviderOrFamily> _refresh(String id) => [
  adminOrderProvider(id),
  adminOrderSearchProvider,
  adminFraudProvider,
  adminHomeProvider,
  adminUserProvider,
];

class _OrderBody extends ConsumerWidget {
  const _OrderBody({required this.order});
  final AdminOrderDetail order;

  Future<void> _image(BuildContext context, WidgetRef ref, String bucket, String? path, String title) async {
    final messenger = ScaffoldMessenger.of(context);
    final url = await ref.read(adminRepositoryProvider).signedUrl(bucket, path);
    if (!context.mounted) return;
    if (url == null) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not open the image. Try again.')));
      return;
    }
    await showProofImage(context, url, title);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final id = o.row.id;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final b = o.buyer;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  StatusChip(status: o.status),
                  if (o.refundedAt != null) const Pill('Refunded', tone: PillTone.info),
                  if (o.proofs.any((p) => p.duplicate)) const Pill('Possible duplicate', tone: PillTone.danger),
                ],
              ),
              const SizedBox(height: 10),
              Text(formatPkr(o.row.totalPaisa, freeLabel: 'Free'), style: context.text.headlineSmall),
              Text(o.items, style: context.text.bodyMedium),
              const SizedBox(height: 10),
              InfoLine('Event', '${o.eventName} · ${o.orgName}'),
              InfoLine('Placed', formatShortDateTime(o.row.createdAt)),
              if (o.submittedAt != null) InfoLine('Proof sent', formatShortDateTime(o.submittedAt!)),
              if (o.decidedAt != null) InfoLine('Decided', formatShortDateTime(o.decidedAt!)),
              if (o.discountPaisa > 0)
                InfoLine(
                  'Discount',
                  '${formatPkr(o.discountPaisa)}${o.promoCode == null ? '' : ' (code ${o.promoCode})'}',
                ),
              if (o.ambassador != null) InfoLine('Ambassador', o.ambassador!),
              if (o.rejectReason != null) InfoLine('Rejected for', o.rejectReason!),
              if (o.refundedAt != null)
                InfoLine('Refunded', '${formatShortDateTime(o.refundedAt!)}${o.refundNote == null ? '' : '\n${o.refundNote}'}'),
              if (o.orgSlug.isNotEmpty && o.eventSlug.isNotEmpty)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push(AppRoutes.orgEvent(o.orgSlug, o.eventSlug)),
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: const Text('Open the event dashboard'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Actions(order: o),
        AdminSection(
          'Buyer',
          trailing: TextButton(onPressed: () => _editBuyer(context, ref), child: const Text('Edit')),
        ),
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InfoLine('Name', o.row.buyerName ?? '-'),
              InfoLine('Email', o.row.buyerEmail ?? '-'),
              InfoLine('Phone', o.row.buyerPhone == null ? '-' : formatPhone(o.row.buyerPhone)),
              if (b == null)
                Text('Bought without an account (paper ticket or a deleted account).', style: muted)
              else ...[
                InfoLine('Account', '${b.name ?? '-'} · ${b.email ?? ''}${b.suspended ? '\nSuspended' : ''}'),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                      onPressed: () => context.push(AppRoutes.adminItem('users', b.id)),
                      child: const Text('Open account'),
                    ),
                    if (b.suspended)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                        onPressed: () async {
                          if (await adminConfirm(
                                context,
                                title: 'Lift the suspension?',
                                body: '${b.name ?? 'This buyer'} can log in and buy tickets again.',
                                yes: 'Lift suspension',
                              ) &&
                              context.mounted) {
                            await runAdminAction(context, ref, 'admin.setUserSuspended', [
                              b.id,
                              false,
                            ], refresh: _refresh(id));
                          }
                        },
                        child: const Text('Lift suspension'),
                      )
                    else
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          foregroundColor: context.tokens.danger,
                        ),
                        onPressed: () => askReason(
                          context,
                          ref,
                          title: 'Suspend ${b.name ?? 'this buyer'}?',
                          body: 'They are logged out and cannot buy tickets or use TickLO until you lift it.',
                          submitLabel: 'Suspend',
                          destructive: true,
                          action: 'admin.setUserSuspended',
                          args: (v) => [b.id, true, v.reason],
                          refresh: _refresh(id),
                        ),
                        child: const Text('Suspend buyer'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        AdminSection('Payment proofs (${o.proofs.length})'),
        if (o.proofs.isEmpty)
          Text(o.row.totalPaisa == 0 ? 'Free order, no payment needed.' : 'No proof uploaded yet.', style: muted)
        else
          for (final p in o.proofs) ...[
            TCard(
              borderColor: p.duplicate ? context.tokens.danger.withValues(alpha: 0.4) : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(formatShortDateTime(p.createdAt), style: context.text.titleSmall)),
                      Pill(
                        p.status == 'approved'
                            ? 'Approved'
                            : p.status == 'rejected'
                            ? 'Rejected'
                            : 'Pending',
                        dense: true,
                        tone: p.status == 'approved'
                            ? PillTone.success
                            : p.status == 'rejected'
                            ? PillTone.danger
                            : PillTone.warning,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InfoLine('Transaction id', p.transactionId ?? '-'),
                  InfoLine('Sender', p.senderName ?? '-'),
                  if (p.paidTo != null) InfoLine('Paid to', p.paidTo!),
                  if (p.rejectReason != null) InfoLine('Rejected for', p.rejectReason!),
                  if (p.duplicate) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.tokens.dangerContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Possible duplicate: ${p.duplicateReasons.map((r) => r == 'transaction_id' ? 'same transaction id' : 'same screenshot').join(', ')}',
                            style: context.text.bodySmall?.copyWith(color: context.tokens.danger),
                          ),
                          Wrap(
                            spacing: 4,
                            children: [
                              for (final d in p.duplicateOrders)
                                TextButton(
                                  onPressed: () => context.push(AppRoutes.adminItem('orders', d.id)),
                                  child: Text('TL-${d.ref}'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (p.screenshotPath != null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () =>
                              _image(context, ref, 'payment-proofs', p.screenshotPath, 'Payment screenshot'),
                          icon: const Icon(Icons.image_outlined, size: 18),
                          label: const Text('Screenshot'),
                        ),
                      if (p.cardPath != null)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                          onPressed: () => _image(context, ref, 'student-cards', p.cardPath, 'Student card'),
                          icon: const Icon(Icons.badge_outlined, size: 18),
                          label: const Text('Student card'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
        AdminSection('Tickets (${o.tickets.length})'),
        if (o.tickets.isEmpty)
          Text('No tickets yet. They are made when the payment is approved.', style: muted)
        else
          TCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final (i, t) in o.tickets.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _TicketRow(ticket: t, orderId: id),
                ],
              ],
            ),
          ),
        if (o.disputes.isNotEmpty) ...[
          AdminSection('Disputes (${o.disputes.length})'),
          for (final d in o.disputes) ...[DisputeCard(dispute: d, showOrder: false), const SizedBox(height: 10)],
        ],
        AdminSection('Society team'),
        if (o.organizers.isEmpty)
          Text('No organizers found.', style: muted)
        else
          TCard(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              children: [
                for (final m in o.organizers)
                  ListTile(
                    dense: true,
                    title: Text(m.name, style: context.text.titleSmall),
                    subtitle: Text(
                      [roleName(m.role), ?m.email, if (m.phone != null) formatPhone(m.phone)].join(' · '),
                      style: muted,
                    ),
                    trailing: m.phone == null
                        ? null
                        : IconButton(
                            tooltip: 'Call',
                            icon: const Icon(Icons.call_outlined),
                            onPressed: () => launchUrl(Uri(scheme: 'tel', path: m.phone)),
                          ),
                  ),
              ],
            ),
          ),
        AdminSection('Audit trail'),
        if (o.audit.isEmpty)
          Text('Nothing recorded yet.', style: muted)
        else
          for (final a in o.audit)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${formatShortDateTime(a.createdAt)} · ${a.label} · ${a.by}${a.reason == null ? '' : '\n${a.reason}'}',
                style: muted,
              ),
            ),
      ],
    );
  }

  Future<void> _editBuyer(BuildContext context, WidgetRef ref) =>
      showAdminSheet<void>(context, _BuyerSheet(order: order, refresh: _refresh(order.row.id)));
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.order});
  final AdminOrderDetail order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = order;
    final id = o.row.id;
    final s = const Size(0, 44);
    final buttons = <Widget>[
      if (o.canDecide) ...[
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: s),
          onPressed: () async {
            if (await adminConfirm(
                  context,
                  title: 'Approve this payment?',
                  body: 'The tickets are made and emailed to the buyer.',
                  yes: 'Approve',
                ) &&
                context.mounted) {
              await runAdminAction(context, ref, 'admin.approveOrder', [id], refresh: _refresh(id));
            }
          },
          child: const Text('Approve payment'),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: s, foregroundColor: context.tokens.danger),
          onPressed: () => askReason(
            context,
            ref,
            title: 'Reject this payment?',
            body: 'The student is emailed with your reason and can upload a new screenshot.',
            reasonLabel: 'Reason (sent to the student)',
            submitLabel: 'Reject payment',
            destructive: true,
            action: 'admin.rejectOrder',
            args: (v) => [id, v.reason],
            refresh: _refresh(id),
          ),
          child: const Text('Reject payment'),
        ),
      ],
      if (o.canResend)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: s),
          onPressed: () async {
            if (await adminConfirm(
                  context,
                  title: 'Send the tickets again?',
                  body: 'The buyer gets the ticket email again at ${o.row.buyerEmail ?? 'their email'}.',
                  yes: 'Send again',
                ) &&
                context.mounted) {
              await runAdminAction(context, ref, 'admin.resendTickets', [id], refresh: _refresh(id));
            }
          },
          icon: const Icon(Icons.forward_to_inbox_outlined, size: 18),
          label: const Text('Resend tickets'),
        ),
      if (o.canRefund)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: s),
          onPressed: () => askReason(
            context,
            ref,
            title: 'Mark TL-${o.row.refCode} refunded?',
            body:
                'Use this after the money went back to the buyer. The order stops counting as paid, '
                'its places become free and its unused tickets stop working.',
            reasonLabel: 'How was the money returned?',
            hint: 'e.g. the JazzCash or bank transaction ID. Saved in the audit log.',
            placeholder: 'JazzCash TID 0123456789, Rs 1,500',
            submitLabel: 'Mark refunded',
            destructive: true,
            action: 'admin.markRefunded',
            args: (v) => [id, v.reason],
            refresh: _refresh(id),
          ),
          icon: const Icon(Icons.undo, size: 18),
          label: const Text('Mark refunded'),
        ),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 8, children: buttons);
  }
}

class _TicketRow extends ConsumerWidget {
  const _TicketRow({required this.ticket, required this.orderId});
  final AdminTicket ticket;
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ticket;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${t.typeName}${t.holder == null ? '' : ' · ${t.holder}'}',
                  style: context.text.titleSmall,
                ),
              ),
              StatusChip(status: t.status),
            ],
          ),
          Text(t.code, style: muted?.copyWith(fontFamily: 'monospace')),
          for (final s in t.scans)
            Text(
              '${formatShortDateTime(s.at)} · ${s.result} · ${s.method}${s.device == null ? '' : ' · ${s.device}'}',
              style: muted,
            ),
          if (t.status == 'valid')
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                style: TextButton.styleFrom(foregroundColor: context.tokens.danger, padding: EdgeInsets.zero),
                onPressed: () => askReason(
                  context,
                  ref,
                  title: 'Cancel ticket ${t.code}?',
                  body: 'Its QR code stops working at the gate. The rest of the order is not changed.',
                  submitLabel: 'Cancel ticket',
                  destructive: true,
                  action: 'admin.cancelTicket',
                  args: (v) => [t.id, v.reason],
                  refresh: _refresh(orderId),
                ),
                child: const Text('Cancel ticket'),
              ),
            ),
        ],
      ),
    );
  }
}

/// One dispute with "Resolve with note" (ADM-05 and the order page).
class DisputeCard extends ConsumerWidget {
  const DisputeCard({super.key, required this.dispute, this.showOrder = true});
  final AdminDispute dispute;
  final bool showOrder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = dispute;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final o = d.order;
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(formatShortDateTime(d.createdAt), style: muted)),
              Pill(d.open ? 'Open' : 'Resolved', dense: true, tone: d.open ? PillTone.danger : PillTone.success),
            ],
          ),
          const SizedBox(height: 6),
          Text(d.message, style: context.text.bodyMedium),
          if (showOrder && o != null) ...[
            const SizedBox(height: 6),
            Text(
              'TL-${o.refCode} · ${o.buyerName ?? '-'} · ${o.eventName ?? ''} · ${formatPkr(o.totalPaisa, freeLabel: 'Free')}',
              style: muted,
            ),
          ],
          if (d.adminNote != null) ...[
            const SizedBox(height: 6),
            Text('Note: ${d.adminNote}', style: muted),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (showOrder && o != null)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => context.push(AppRoutes.adminItem('orders', o.id)),
                  child: const Text('Open order'),
                ),
              if (d.open)
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                  onPressed: () => askReason(
                    context,
                    ref,
                    title: 'Resolve this dispute?',
                    body: 'Write what was done. It is saved with the dispute.',
                    reasonLabel: 'Resolution note',
                    submitLabel: 'Resolve',
                    action: 'admin.resolveDispute',
                    args: (v) => [d.id, v.reason],
                    refresh: [
                      adminFraudProvider,
                      adminHomeProvider,
                      if (o != null) adminOrderProvider(o.id),
                    ],
                  ),
                  child: const Text('Resolve with note'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BuyerSheet extends ConsumerStatefulWidget {
  const _BuyerSheet({required this.order, required this.refresh});
  final AdminOrderDetail order;
  final List<ProviderOrFamily> refresh;

  @override
  ConsumerState<_BuyerSheet> createState() => _BuyerSheetState();
}

class _BuyerSheetState extends ConsumerState<_BuyerSheet> {
  late final _name = TextEditingController(text: widget.order.row.buyerName ?? '');
  late final _email = TextEditingController(text: widget.order.row.buyerEmail ?? '');
  late final _phone = TextEditingController(text: widget.order.row.buyerPhone ?? '');
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final phone = _phone.text.trim();
    setState(() {
      _errors = {
        if (name.length < 2) 'name': 'Name is required',
        if (phone.isNotEmpty && normalizePhone(phone) == null) 'phone': 'Enter a Pakistani mobile number, e.g. 0300 1234567',
      };
      _error = null;
    });
    if (_errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await runAdminAction(
        context,
        ref,
        'admin.updateBuyer',
        [
          widget.order.row.id,
          {'name': name, 'email': _email.text.trim(), 'phone': phone},
        ],
        refresh: widget.refresh,
        throwFailure: true,
      );
      nav.pop();
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Edit buyer details', style: context.text.titleLarge),
      const SizedBox(height: 6),
      Text(
        'Fixes a typo on the order and its tickets. The change is saved in the audit log.',
        style: context.text.bodyMedium,
      ),
      const SizedBox(height: 14),
      if (_error != null) ...[
        Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        const SizedBox(height: 8),
      ],
      LabeledField(
        label: 'Name',
        controller: _name,
        error: _errors['name'],
        capitalization: TextCapitalization.words,
      ),
      LabeledField(
        label: 'Email',
        controller: _email,
        error: _errors['email'],
        keyboard: TextInputType.emailAddress,
      ),
      LabeledField(
        label: 'Phone',
        controller: _phone,
        error: _errors['phone'],
        hint: pkPhoneHint,
        keyboard: TextInputType.phone,
      ),
      const SizedBox(height: 6),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save')),
    ],
  );
}
