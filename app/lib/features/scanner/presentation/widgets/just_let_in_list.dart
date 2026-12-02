import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/scanner/domain/recent_entry.dart';

/// D-093: people this phone just let in, each with Undo (volunteers: within
/// 2 minutes, organizers: any time).
class JustLetInList extends StatelessWidget {
  const JustLetInList({
    super.key,
    required this.entries,
    required this.organizer,
    required this.undoingId,
    required this.onUndo,
  });

  final List<RecentEntry> entries;
  final bool organizer;
  final String? undoingId;
  final void Function(RecentEntry entry) onUndo;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Just let in on this phone',
                  style: context.text.titleSmall?.copyWith(color: TickloColors.navy),
                ),
              ),
              Text(
                organizer ? 'Undo any time' : '2 min Undo',
                style: context.text.labelSmall?.copyWith(color: TickloColors.onSurfaceVariant),
              ),
            ],
          ),
          const Divider(color: TickloColors.outlineVariant),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.name,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(color: TickloColors.navy),
                        ),
                        Text(
                          [
                            ?e.ticketType,
                            formatTime(e.at.toUtc()),
                            if (!organizer) '(${(120 - now.difference(e.at).inSeconds).clamp(0, 120)}s left)',
                          ].join(' · '),
                          style: context.text.bodySmall?.copyWith(color: TickloColors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(70, 38),
                      backgroundColor: TickloColors.dangerContainer,
                      foregroundColor: TickloColors.danger,
                    ),
                    onPressed: undoingId == e.ticketId ? null : () => onUndo(e),
                    child: undoingId == e.ticketId
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Undo'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
