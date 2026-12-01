import 'package:flutter/material.dart';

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
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Just let in on this phone${organizer ? '' : ' · let someone in by mistake? Undo within 2 minutes'}',
          style: text.bodySmall?.copyWith(color: Colors.white70),
        ),
        const SizedBox(height: 8),
        for (final e in entries)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        style: text.titleSmall?.copyWith(color: Colors.white),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (e.ticketType != null)
                        Text(
                          e.ticketType!,
                          style: text.bodySmall?.copyWith(color: Colors.white70),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                  onPressed: undoingId == e.ticketId ? null : () => onUndo(e),
                  icon: undoingId == e.ticketId
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.undo, size: 18),
                  label: const Text('Undo'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
