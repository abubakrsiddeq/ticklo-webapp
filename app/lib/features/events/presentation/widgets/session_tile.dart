import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/poster.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/events/domain/session_summary.dart';

/// A session in a festival schedule: banner, time, venue, seats and one action.
class SessionTile extends StatelessWidget {
  const SessionTile({super.key, required this.session, required this.onTap, this.action, this.actionEnabled = true});

  final FestivalSession session;
  final VoidCallback onTap;

  /// "Get ticket", "Register", "Apply", "Full" or "Closed".
  final String? action;
  final bool actionEnabled;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final now = DateTime.now();
    return TCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      borderColor: s.isNow(now) ? context.colors.primary : null,
      borderWidth: s.isNow(now) ? 1.5 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            height: 112,
            child: Poster(url: s.posterUrl, name: s.name, compact: true),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (s.isNow(now)) ...[
                        const Pill('Now', tone: PillTone.brand, dense: true),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: Text(
                          '${kindEmoji(s.kind)} ${formatTime(s.startsAt)} to ${formatTime(s.endsAt)}',
                          style: context.text.labelSmall?.copyWith(
                            fontSize: 12,
                            color: context.colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(s.name, style: context.text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (s.venue?.isNotEmpty == true)
                    Text(
                      s.venue!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (s.passAccess && !s.isCompetition)
                        const Pill('Included in passes', tone: PillTone.success, dense: true)
                      else if (s.remaining != null)
                        Pill(
                          s.full ? 'Full' : '${s.remaining} ${s.isCompetition ? 'places' : 'seats'} left',
                          tone: s.full ? PillTone.neutral : PillTone.warning,
                          dense: true,
                        ),
                      const Spacer(),
                      if (action != null)
                        Text(
                          action!,
                          style: context.text.labelMedium?.copyWith(
                            color: actionEnabled ? context.colors.primary : context.colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
