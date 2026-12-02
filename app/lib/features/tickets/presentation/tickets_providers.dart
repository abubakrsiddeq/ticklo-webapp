import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/tickets/data/tickets_repository.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/ticket_session.dart';

/// My tickets, offline first: the copy saved on the phone shows at once, then
/// a refresh from the server replaces it. Without internet the saved copy
/// stays, marked [MyTickets.isOffline].
final myTicketsProvider = AsyncNotifierProvider<MyTicketsNotifier, MyTickets>(MyTicketsNotifier.new);

class MyTicketsNotifier extends AsyncNotifier<MyTickets> {
  String? _userId;

  TicketsRepository get _repo => ref.read(ticketsRepositoryProvider);

  @override
  Future<MyTickets> build() async {
    // Only the user id matters: a token refresh must not reload everything.
    final userId = ref.watch(currentUserProvider.select((u) => u?.id));
    _userId = userId;
    if (userId == null) return MyTickets.empty;

    final saved = await _repo.readSaved(userId);
    if (saved != null) {
      unawaited(Future.microtask(() => _refreshQuietly(userId, saved)));
      return saved;
    }
    return _repo.refresh(userId); // first time on this phone: needs internet
  }

  /// Pull to refresh. Keeps the saved copy (marked offline) when it fails.
  Future<void> refresh() async {
    final userId = _userId;
    if (userId == null) return;
    final current = state.value;
    if (current == null) {
      ref.invalidateSelf();
      await future;
      return;
    }
    await _refreshQuietly(userId, current);
  }

  Future<void> _refreshQuietly(String userId, MyTickets saved) async {
    try {
      final fresh = await _repo.refresh(userId, saved: saved);
      if (ref.mounted && _userId == userId) state = AsyncData(fresh);
    } on Object {
      if (ref.mounted && _userId == userId) state = AsyncData((state.value ?? saved).copyWith(isOffline: true));
    }
  }

  /// The gate scanned a ticket while its screen was open (Realtime).
  Future<void> applyLiveUpdate(String ticketId, Map<String, dynamic> row) async {
    final current = state.value;
    final userId = _userId;
    final ticket = current?.byId(ticketId);
    if (current == null || userId == null || ticket == null) return;
    final status = row['status'];
    final checkedIn = row['checked_in_at'];
    final updated = current.copyWith(
      tickets: [
        for (final t in current.tickets)
          t.id == ticketId
              ? t.copyWith(
                  status: status is String ? status : null,
                  checkedInAt: checkedIn is String ? DateTime.parse(checkedIn) : null,
                )
              : t,
      ],
    );
    state = AsyncData(updated);
    await _repo.save(userId, updated);
  }
}

/// Live changes to one ticket row while its screen is open, so "Used at…"
/// appears the moment the gate scans it (like the web's TicketQr). RLS only
/// sends rows the user may read.
final ticketLiveUpdatesProvider = StreamProvider.autoDispose.family<Map<String, dynamic>, String>((ref, ticketId) {
  final db = ref.watch(supabaseClientProvider);
  final controller = StreamController<Map<String, dynamic>>();
  final channel = db
      .channel('ticket-$ticketId')
      .onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'tickets',
        filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: ticketId),
        callback: (payload) => controller.add(payload.newRecord),
      )
      .subscribe();
  ref.onDispose(() {
    unawaited(db.removeChannel(channel));
    unawaited(controller.close());
  });
  return controller.stream;
});

/// Sessions a festival ticket opens, with entry times (online).
final ticketSessionsProvider = FutureProvider.autoDispose.family<List<TicketSession>, String>((ref, ticketId) {
  return ref.watch(ticketsRepositoryProvider).sessionsOf(ticketId);
});
