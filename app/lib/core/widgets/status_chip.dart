import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';

enum _Tone { success, warning, info, danger, neutral }

/// Same labels and colours as web/components/status-badge.tsx.
const _statuses = <String, (String, _Tone)>{
  // orders
  'awaiting_payment': ('Awaiting payment', _Tone.warning),
  'under_review': ('Review mein hai', _Tone.info),
  'approved': ('Approved', _Tone.success),
  'rejected': ('Rejected', _Tone.danger),
  'expired': ('Expired', _Tone.neutral),
  // tickets
  'valid': ('Valid', _Tone.success),
  'checked_in': ('Used', _Tone.neutral),
  'cancelled': ('Cancelled', _Tone.danger),
};

/// A small coloured badge for an order or ticket status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = _statuses[status] ?? (status, _Tone.neutral);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final color = switch (tone) {
      _Tone.success => dark ? TickloColors.greenLight : TickloColors.greenDark,
      _Tone.warning => dark ? const Color(0xFFFFC857) : const Color(0xFF8A5A00),
      _Tone.info => dark ? const Color(0xFF8AB4FF) : const Color(0xFF1D4ED8),
      _Tone.danger => dark ? const Color(0xFFFF8A80) : TickloColors.danger,
      _Tone.neutral => dark ? const Color(0xFFB0BEC5) : const Color(0xFF546E7A),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
