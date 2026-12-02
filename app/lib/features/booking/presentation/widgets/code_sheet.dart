import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/code_preview.dart';

/// "Promo or ambassador code": checks the code with the server (rate limited)
/// and returns it. The real discount is computed by Postgres.
Future<CodePreview?> showCodeSheet(BuildContext context, {required String eventId, CodePreview? current}) =>
    showModalBottomSheet<CodePreview>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CodeSheet(eventId: eventId, current: current),
    );

class _CodeSheet extends ConsumerStatefulWidget {
  const _CodeSheet({required this.eventId, this.current});
  final String eventId;
  final CodePreview? current;

  @override
  ConsumerState<_CodeSheet> createState() => _CodeSheetState();
}

class _CodeSheetState extends ConsumerState<_CodeSheet> {
  late final _code = TextEditingController(text: widget.current?.code ?? '');
  late CodePreview? _preview = widget.current;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final value = _code.text.trim();
    if (value.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final p = await ref.read(bookingRepositoryProvider).checkCode(widget.eventId, value);
      setState(() => _preview = p);
    } on BookingFailure catch (e) {
      setState(() {
        _preview = null;
        _error = e.websiteOutdated ? 'Codes in the app are not ready yet.' : e.message;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _preview;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Promo or ambassador code', style: context.text.headlineSmall),
            const SizedBox(height: 14),
            Text('Enter code', style: context.text.titleSmall),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    autofocus: true,
                    textCapitalization: TextCapitalization.characters,
                    style: monoStyle(size: 16, weight: FontWeight.w600),
                    decoration: InputDecoration(hintText: 'e.g. FAST20', errorText: _error),
                    onSubmitted: (_) => _apply(),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 52,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: context.colors.secondary,
                      minimumSize: const Size(84, 52),
                    ),
                    onPressed: _busy ? null : _apply,
                    child: _busy
                        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Apply'),
                  ),
                ),
              ],
            ),
            if (p != null) ...[
              const SizedBox(height: 14),
              InfoBanner(
                tone: PillTone.success,
                icon: Icons.check_circle_rounded,
                title: p.label.replaceFirst(' added', ''),
                body: p.kind == 'ambassador' ? 'Your friend gets the credit for this booking.' : null,
              ),
            ],
            const SizedBox(height: 12),
            const InfoBanner(
              icon: Icons.auto_awesome_outlined,
              title: 'Only one discount per order: the bigger one wins',
              body: 'If you have an ambassador code and a promo code, TickLO applies the one that saves you more.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: p == null ? null : () => Navigator.pop(context, p),
              child: Text(p == null ? 'Apply a code first' : 'Use ${p.code}'),
            ),
            if (widget.current != null)
              TextButton(onPressed: () => Navigator.pop(context, CodePreview.none), child: const Text('Remove code')),
          ],
        ),
      ),
    );
  }
}

/// Estimated discount for the review step (Postgres decides the real one).
int estimateDiscount(CodePreview? p, {required int totalPaisa, required int quantity}) {
  if (p == null || p.code.isEmpty || quantity < p.minTickets) return 0;
  final off = switch (p.discountType) {
    'percent' => (totalPaisa * p.discountValue / 100).round(),
    'fixed' => p.discountValue.toInt() * quantity,
    _ => 0,
  };
  return off.clamp(0, totalPaisa);
}

String discountLine(CodePreview p) => switch (p.discountType) {
  'percent' => '${p.discountValue.toStringAsFixed(p.discountValue % 1 == 0 ? 0 : 1)}% off',
  'fixed' => '${formatPkr(p.discountValue.toInt())} off each ticket',
  _ => 'no discount',
};
