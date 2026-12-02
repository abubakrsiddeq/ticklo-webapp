import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/scanner/data/scanner_repository.dart';
import 'package:ticklo/features/scanner/domain/attendee.dart';
import 'package:ticklo/features/scanner/domain/recent_entry.dart';
import 'package:ticklo/features/scanner/domain/scanner_failure.dart';

/// "QR not working? Find by name": search the guest list and check someone in
/// by hand. The list (names, phone digits) stays in memory only and is
/// fetched fresh each time; check-in needs internet like scanning (D-104).
class FindByNameSheet extends ConsumerStatefulWidget {
  const FindByNameSheet({
    super.key,
    required this.eventId,
    required this.sessionId,
    required this.organizer,
    required this.onCheckedIn,
    required this.onUndo,
  });

  final String eventId;
  final String? sessionId;

  /// Organizers can undo any check-in from the list (D-093).
  final bool organizer;
  final ValueChanged<RecentEntry> onCheckedIn;

  /// Asks for confirmation and undoes; returns whether it was undone.
  final Future<bool> Function(String ticketId, String name) onUndo;

  @override
  ConsumerState<FindByNameSheet> createState() => _FindByNameSheetState();
}

class _FindByNameSheetState extends ConsumerState<FindByNameSheet> {
  List<Attendee>? _rows;
  String? _error;
  String _query = '';
  String? _busyId;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rows = await ref
          .read(scannerRepositoryProvider)
          .attendees(eventId: widget.eventId, sessionId: widget.sessionId);
      if (mounted) setState(() => _rows = rows);
    } on ScannerFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Object {
      if (mounted) setState(() => _error = 'Could not load the list. Try again.');
    }
  }

  void _toast(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  void _replace(Attendee updated) {
    setState(() => _rows = [for (final r in _rows ?? <Attendee>[]) r.ticketId == updated.ticketId ? updated : r]);
  }

  Future<void> _checkIn(Attendee a) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Check in ${a.holderName}?'),
        content: Text('${a.ticketType}${a.requiresStudentCard ? '\n\nCheck their student card first.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Check in')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busyId = a.ticketId);
    try {
      final res = await ref
          .read(scannerRepositoryProvider)
          .manualCheckIn(ticketId: a.ticketId, sessionId: widget.sessionId);
      if (!mounted) return;
      switch (res.result) {
        case 'ok':
          _toast('${a.holderName} checked in');
          _replace(a.copyWith(status: 'checked_in', checkedInAt: res.checkedInAt ?? DateTime.now()));
          widget.onCheckedIn(
            RecentEntry(ticketId: a.ticketId, name: a.holderName, ticketType: a.ticketType, at: DateTime.now()),
          );
        case 'already_used':
          _toast('Already used${res.checkedInAt != null ? ' at ${formatTime(res.checkedInAt!)}' : ''}');
          unawaited(_load());
        case 'not_allowed':
          _toast("You can't check in for this event.");
        default:
          _toast("This ticket can't be checked in.");
      }
    } on ScannerFailure catch (e) {
      if (mounted) _toast(e.message);
    } on Object {
      if (mounted) _toast('Could not check in. Try again.');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _undo(Attendee a) async {
    setState(() => _busyId = a.ticketId);
    final done = await widget.onUndo(a.ticketId, a.holderName);
    if (!mounted) return;
    setState(() => _busyId = null);
    if (done) _replace(a.copyWith(status: 'valid'));
  }

  @override
  Widget build(BuildContext context) {
    final muted = buildTheme(Brightness.light).colorScheme.onSurfaceVariant;
    final rows = (_rows ?? const <Attendee>[]).where((r) => r.matches(_query)).take(100).toList();

    return Theme(
      data: buildTheme(Brightness.light),
      child: Builder(builder: (context) => _sheet(context, rows, muted)),
    );
  }

  Widget _sheet(BuildContext context, List<Attendee> rows, Color muted) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Find by name', style: theme.textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Search by name, ticket code, the serial on a paper ticket or the last 4 digits of the phone.',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: const InputDecoration(
                    hintText: 'Name, code, serial or phone digits',
                    prefixIcon: Icon(Icons.search),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _error != null && _rows == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton(onPressed: _load, child: const Text('Try again')),
                        ],
                      ),
                    ),
                  )
                : _rows == null
                ? const Center(child: CircularProgressIndicator())
                : rows.isEmpty
                ? Center(
                    child: Text('No matching tickets.', style: TextStyle(color: muted)),
                  )
                : ListView.separated(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                      final r = rows[i];
                      final busy = _busyId == r.ticketId;
                      final details = [
                        if (r.phoneLast4 != null) 'Mobile ···${r.phoneLast4}',
                        if (r.university?.isNotEmpty == true) r.university!,
                        if (r.requiresStudentCard) 'Student card',
                      ].join(' · ');
                      return TCard(
                        color: r.isUsed ? context.tokens.surfaceLow : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    r.holderName,
                                    style: context.text.titleMedium,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Pill(
                                  r.isUsed
                                      ? 'Used${r.checkedInAt != null ? ' at ${formatTime(r.checkedInAt!)}' : ''}'
                                      : 'Valid',
                                  tone: r.isUsed ? PillTone.neutral : PillTone.success,
                                  dense: true,
                                ),
                              ],
                            ),
                            if (details.isNotEmpty)
                              Text(details, style: context.text.bodySmall?.copyWith(color: muted)),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(child: Text(r.ticketType, style: context.text.bodySmall)),
                                Text(
                                  r.serial != null ? 'Printed ${r.serial}' : '#${r.code}',
                                  style: monoStyle(size: 12, color: muted),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (!r.isUsed)
                              FilledButton(
                                onPressed: busy ? null : () => _checkIn(r),
                                child: busy
                                    ? const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Text('Let in (logged with your name)'),
                              )
                            else if (widget.organizer)
                              OutlinedButton(
                                onPressed: busy ? null : () => _undo(r),
                                child: const Text('Undo check-in (organizer)'),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
