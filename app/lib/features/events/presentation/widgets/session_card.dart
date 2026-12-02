import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';

/// A session inside a festival ("Inside festivals"): opens the session page.
class SessionCard extends StatelessWidget {
  const SessionCard({super.key, required this.session});
  final SessionSummary session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    return TCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push(AppRoutes.session(s.eventId, s.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(child: Pill('Inside ${s.eventName}', tone: PillTone.info, dense: true)),
              const SizedBox(width: 8),
              Text(
                '${kindEmoji(s.kind)} ${kindLabel(s.kind)}',
                style: context.text.labelSmall?.copyWith(color: context.colors.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(s.name, style: context.text.titleMedium, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(
            [formatWhen(s.startsAt, s.endsAt), if (s.venue?.isNotEmpty == true) s.venue!].join(' · '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
