import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/tickets/data/tickets_cache.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/qr_token.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';

const _ticketSelect = '''
  id, code, status, checked_in_at, holder_name, order_id, created_at,
  ticket_types!inner ( name, requires_student_card ),
  events!inner ( id, name, venue, starts_at, ends_at, status, poster_url, organizations!inner ( name ) )
''';

/// Loads the student's tickets and bookings (same queries as web/app/me/tickets)
/// and their QR tokens from the ticket-token Edge Function.
///
/// Security: every query is also filtered by owner / user id, because RLS
/// lets organizers read all tickets of their own events too, and those must
/// never show up as "my" tickets.
class TicketsRepository {
  TicketsRepository(this._db, this._cache);

  final SupabaseClient _db;
  final TicketsCache _cache;

  Future<MyTickets?> readSaved(String userId) => _cache.read(userId);

  /// Fetches everything from the server, keeps QR tokens already saved on the
  /// phone (they never change, D-037), asks for missing ones, and saves the
  /// result for offline use. Throws when offline.
  Future<MyTickets> refresh(String userId, {MyTickets? saved}) async {
    final (ticketRows, orderRows) = await (
      _db.from('tickets').select(_ticketSelect).eq('owner_id', userId).order('created_at'),
      _db
          .from('orders')
          .select('id, ref_code, status, total_paisa, hold_expires_at, events!inner ( name, ends_at )')
          .eq('user_id', userId)
          .inFilter('status', ['awaiting_payment', 'under_review', 'rejected'])
          .order('created_at', ascending: false),
    ).wait;

    // D-044: which of these events are festivals with sessions
    final eventIds = {for (final r in ticketRows) (r['events'] as Map<String, dynamic>)['id'] as String};
    final festivalIds = eventIds.isEmpty
        ? <String>{}
        : {
            for (final r in await _db.from('event_sessions').select('event_id').inFilter('event_id', eventIds.toList()))
              r['event_id'] as String,
          };

    final savedTokens = {
      for (final t in saved?.tickets ?? const <Ticket>[])
        if (t.qrToken != null) t.id: t.qrToken!,
    };
    var tickets = [
      for (final r in ticketRows)
        Ticket.fromRow(
          r,
          eventHasSessions: festivalIds.contains((r['events'] as Map<String, dynamic>)['id']),
          qrToken: savedTokens[r['id']],
        ),
    ];
    tickets = await _fillQrTokens(tickets);

    final now = DateTime.now();
    final result = MyTickets(
      tickets: tickets,
      pendingOrders: [for (final r in orderRows) PendingOrder.fromRow(r)].where((o) => o.isActive(now)).toList(),
      updatedAt: now.toUtc(),
    );
    await _cache.write(userId, result);
    return result;
  }

  /// Saves a status change seen live (the gate scanned the ticket).
  Future<void> save(String userId, MyTickets data) => _cache.write(userId, data);

  /// Asks the server for QR tokens the phone does not have yet, a few at a time.
  /// A ticket whose token cannot be fetched now keeps none and gets another try
  /// on the next refresh.
  Future<List<Ticket>> _fillQrTokens(List<Ticket> tickets) async {
    final now = DateTime.now();
    final missing = tickets.where((t) => t.needsQrToken(now)).toList();
    final tokens = <String, String>{};
    for (var i = 0; i < missing.length; i += 4) {
      final batch = missing.skip(i).take(4);
      final results = await Future.wait(batch.map((t) => _fetchQrToken(t.id)));
      for (final (j, t) in batch.indexed) {
        if (results[j] != null) tokens[t.id] = results[j]!;
      }
    }
    return [for (final t in tickets) tokens.containsKey(t.id) ? t.copyWith(qrToken: tokens[t.id]) : t];
  }

  Future<String?> _fetchQrToken(String ticketId) async {
    try {
      final res = await _db.functions.invoke('ticket-token', body: {'ticket_id': ticketId});
      final data = res.data;
      final token = data is Map<String, dynamic> ? data['token'] : null;
      // Only keep a token that really is this ticket's (never show a wrong QR).
      return token is String && isQrTokenForTicket(token, ticketId) ? token : null;
    } on FunctionException {
      return null;
    }
  }
}

final ticketsRepositoryProvider = Provider(
  (ref) => TicketsRepository(ref.watch(supabaseClientProvider), const TicketsCache()),
);
