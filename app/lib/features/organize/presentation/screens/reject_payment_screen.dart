import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/payments_repository.dart';

/// PAY-08 reject a payment with a reason (design 94). The buyer gets the
/// reason by email and can upload a new screenshot while the sale is open.
/// Pops `true` when rejected.
class RejectPaymentScreen extends ConsumerStatefulWidget {
  const RejectPaymentScreen({super.key, required this.orgSlug, required this.order});
  final String orgSlug;
  final PayOrder order;

  @override
  ConsumerState<RejectPaymentScreen> createState() => _RejectPaymentScreenState();
}

class _RejectPaymentScreenState extends ConsumerState<RejectPaymentScreen> {
  final _message = TextEditingController();
  int? _picked;
  bool _busy = false;
  String? _error;

  PayOrder get _o => widget.order;

  /// Quick reasons (same as the website) with the message each one starts.
  late final List<(String, String)> _reasons = [
    ('Amount does not match', 'Amount sent does not match ${formatPkr(_o.totalPaisa)}.'),
    (
      'Reference code missing',
      'We could not find your reference code ${_o.refCode} with the payment. Please send the right screenshot.',
    ),
    ('Screenshot is unclear', 'The screenshot is unclear. Please upload a clear, full screenshot of the payment.'),
    ('Payment not received in our account', 'This payment has not reached our account.'),
    if (_o.requiresStudentCard) ('Student card missing or not valid', 'The student card is missing or not valid.'),
    if (_o.isDuplicate)
      ('Same proof used before', 'This screenshot or transaction ID was already used for another order.'),
  ];

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final reason = _message.text.trim();
    if (reason.length < 3) {
      setState(() => _error = 'Please write a reason the buyer will understand.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('orders.reject', [
        widget.orgSlug,
        _o.id,
        {'reason': reason},
      ]);
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Rejected. The buyer was emailed.')));
      nav.pop(true);
    } on ActionFailure catch (e) {
      setState(() => _error = e.fieldErrors['reason'] ?? e.message);
    } on Object catch (e) {
      setState(() => _error = actionError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      appBar: TAppBar(
        title: 'Reject payment',
        center: true,
        closeIcon: true,
        onBack: () => Navigator.of(context).pop(false),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          TCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${_o.buyerName} · ${_o.refCode}', style: context.text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  'Expected ${formatPkr(_o.totalPaisa, freeLabel: 'Free')} · ${_o.itemsLabel}',
                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('Pick a reason', style: context.text.titleSmall),
          const SizedBox(height: 8),
          for (final (i, (label, text)) in _reasons.indexed) ...[
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() {
                _picked = i;
                _message.text = text;
                _error = null;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: _picked == i ? t.dangerContainer : t.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _picked == i ? t.danger : context.colors.outlineVariant,
                    width: _picked == i ? 1.5 : 1,
                  ),
                ),
                child: Text(label, style: context.text.titleSmall),
              ),
            ),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 10),
          Text('Message shown to the buyer', style: context.text.titleSmall),
          const SizedBox(height: 8),
          TextField(
            controller: _message,
            maxLines: 4,
            minLines: 3,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(hintText: 'Tell the buyer what to fix', errorText: _error, errorMaxLines: 3),
          ),
          const SizedBox(height: 8),
          const InfoBanner(
            icon: Icons.info_outline,
            title: 'The buyer sees this reason by email',
            body: 'They can upload a new screenshot while the sale is open.',
          ),
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: t.danger, minimumSize: const Size.fromHeight(52)),
          onPressed: _busy ? null : _send,
          child: Text(_busy ? 'Sending…' : 'Send rejection'),
        ),
      ),
    );
  }
}
