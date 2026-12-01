/// Someone this phone just let in, for "Just let in" with Undo (D-093).
class RecentEntry {
  const RecentEntry({required this.ticketId, required this.name, required this.at, this.ticketType});

  final String ticketId;
  final String name;
  final String? ticketType;
  final DateTime at;

  /// Gate volunteers may undo their own check-in within 2 minutes; organizers
  /// any time. The server checks this again (undo_check_in).
  static const undoWindow = Duration(minutes: 2);

  static const maxShown = 5;

  bool canUndo({required bool organizer, required DateTime now}) => organizer || now.difference(at) < undoWindow;

  /// Newest first, one row per ticket, at most [maxShown].
  static List<RecentEntry> add(List<RecentEntry> list, RecentEntry entry) =>
      [entry, ...list.where((e) => e.ticketId != entry.ticketId)].take(maxShown).toList();
}
