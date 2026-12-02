import 'package:flutter/material.dart';

import 'package:ticklo/core/widgets/pill.dart';

/// Same labels as web/components/status-badge.tsx.
const _statuses = <String, (String, PillTone)>{
  // orders
  'awaiting_payment': ('Awaiting payment', PillTone.warning),
  'under_review': ('Review mein hai', PillTone.warning),
  'approved': ('Approved', PillTone.success),
  'rejected': ('Rejected', PillTone.danger),
  'expired': ('Expired', PillTone.neutral),
  // tickets
  'valid': ('Valid', PillTone.success),
  'checked_in': ('Used', PillTone.neutral),
  'cancelled': ('Cancelled', PillTone.danger),
};

/// A small coloured badge for an order or ticket status.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});
  final String status;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = _statuses[status] ?? (status, PillTone.neutral);
    return Pill(label, tone: tone);
  }
}
