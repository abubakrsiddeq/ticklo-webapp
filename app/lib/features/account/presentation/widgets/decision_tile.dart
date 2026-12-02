import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/domain/decision.dart';

/// One decision on a timeline: icon, label pill, subject, who and why.
class DecisionTile extends StatelessWidget {
  const DecisionTile({super.key, required this.decision, this.last = false, this.onTap});
  final Decision decision;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final d = decision;
    final t = context.tokens;
    final (tone, icon, bg, fg) = d.approved
        ? (PillTone.success, Icons.check_circle_outline, t.successContainer, t.success)
        : d.rejected
        ? (PillTone.danger, Icons.cancel_outlined, t.dangerContainer, t.danger)
        : (PillTone.info, Icons.info_outline, t.infoContainer, t.info);
    final groupIcon = switch (d.group) {
      'teams' => Icons.groups_2_outlined,
      'ambassador' => Icons.campaign_outlined,
      _ => icon,
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                child: Icon(groupIcon, size: 18, color: fg),
              ),
              if (!last) Expanded(child: Container(width: 2, color: context.colors.outlineVariant)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 12),
              child: TCard(
                padding: const EdgeInsets.all(12),
                onTap: onTap,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Pill(d.label, tone: tone, dense: true),
                        const Spacer(),
                        Text(
                          formatShortDateTime(d.createdAt),
                          style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      [d.eventName, d.subject].whereType<String>().where((s) => s.isNotEmpty).join(' · '),
                      style: context.text.titleSmall,
                    ),
                    Text(
                      'By ${d.who}${d.amountPaisa != null && d.amountPaisa! > 0 ? ' · ${formatPkr(d.amountPaisa!)}' : ''}'
                      '${d.reason?.trim().isNotEmpty == true ? '\n${d.reasonLabel}: ${d.reason!.trim()}' : ''}',
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
