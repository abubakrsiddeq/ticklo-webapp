import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/presentation/booking_providers.dart';

/// ADM-04 "Paise bheje magar approve nahi hua": the TickLO team looks into it
/// and contacts the society.
class ReportProblemScreen extends ConsumerStatefulWidget {
  const ReportProblemScreen({super.key, required this.orderId});
  final String orderId;

  @override
  ConsumerState<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends ConsumerState<ReportProblemScreen> {
  final _message = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.length < 10) {
      setState(() => _error = 'Please write a few words (at least 10 characters).');
      return;
    }
    final userId = ref.read(currentUserProvider)?.id;
    if (userId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(bookingRepositoryProvider).report(orderId: widget.orderId, userId: userId, message: text);
      ref.invalidate(orderReportsProvider(widget.orderId));
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Thanks. TickLO will look into it and contact the organizer.')));
      context.pop();
    } on BookingFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reports = ref.watch(orderReportsProvider(widget.orderId)).value ?? const [];
    final order = ref.watch(checkoutOrderProvider(widget.orderId)).value;
    return Scaffold(
      appBar: TAppBar(title: 'Report a problem', subtitle: order == null ? null : 'Ref ${order.refCode}'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const InfoBanner(
            icon: Icons.support_agent_rounded,
            title: 'I sent the money but my payment is not approved',
            body: 'Tell the TickLO team what happened. They check your proof and contact the society for you.',
          ),
          const SizedBox(height: 18),
          Text('What happened?', style: context.text.titleSmall),
          const SizedBox(height: 6),
          TextField(
            controller: _message,
            maxLines: 5,
            maxLength: 2000,
            decoration: const InputDecoration(
              hintText: 'e.g. I paid Rs 1,920 from Meezan Bank on Friday at 2 PM, the TID is in my screenshot.',
            ),
          ),
          if (_error != null) ...[const SizedBox(height: 8), ErrorBox(message: _error!)],
          if (reports.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text('Your earlier reports', style: context.text.titleSmall),
            const SizedBox(height: 8),
            for (final r in reports)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InfoBanner(
                  tone: r.isOpen ? PillTone.warning : PillTone.success,
                  icon: r.isOpen ? Icons.schedule : Icons.check_circle_outline,
                  title: r.isOpen ? 'Open since ${formatShortDateTime(r.createdAt)}' : 'Resolved',
                  body: r.isOpen ? r.message : "TickLO's note: ${r.adminNote ?? 'Resolved.'}",
                ),
              ),
          ],
        ],
      ),
      bottomNavigationBar: BottomActionBar(
        child: FilledButton(
          onPressed: _busy || reports.any((r) => r.isOpen) ? null : _send,
          child: Text(reports.any((r) => r.isOpen) ? 'Already reported' : 'Send report'),
        ),
      ),
    );
  }
}
