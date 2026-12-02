import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';

/// FES-13 published results of a competition: a small podium.
class ResultsCard extends StatelessWidget {
  const ResultsCard({super.key, required this.session});
  final FestivalSession session;

  static const _medals = {1: '🥇', 2: '🥈', 3: '🥉'};

  @override
  Widget build(BuildContext context) {
    return TCard(
      color: context.tokens.successContainer.withValues(alpha: 0.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('🏆 Results · ${session.name}', style: context.text.titleMedium),
          const SizedBox(height: 10),
          for (final r in session.results)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(_medals[r.place] ?? '#${r.place}', style: const TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.name, style: context.text.titleSmall),
                        if (r.label.isNotEmpty)
                          Text(
                            r.label,
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
