import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/qr_token.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/domain/ticket_event.dart';
import 'package:ticklo/features/tickets/domain/ticket_group.dart';

final now = DateTime.utc(2026, 12, 10, 12);
const ticketId = '3f2a9c1e-5b7d-4e8f-9a0b-1c2d3e4f5a6b';

/// A token in the server's T2 format for [id] (signature part is fake).
String tokenFor(String id) {
  final hex = id.replaceAll('-', '');
  final bytes = [for (var i = 0; i < 32; i += 2) int.parse(hex.substring(i, i + 2), radix: 16)];
  final b64 = base64Url.encode(bytes).replaceAll('=', '');
  return 'T2.$b64.${base64Url.encode(List.filled(16, 7)).replaceAll('=', '')}';
}

TicketEvent event({String id = 'e1', int startsInDays = 2, String status = 'published', bool sessions = false}) =>
    TicketEvent(
      id: id,
      name: 'Event $id',
      venue: 'Main hall',
      startsAt: now.add(Duration(days: startsInDays)),
      endsAt: now.add(Duration(days: startsInDays, hours: 4)),
      status: status,
      posterUrl: null,
      societyName: 'Music Society',
      hasSessions: sessions,
    );

Ticket ticket({
  String id = ticketId,
  String status = 'valid',
  TicketEvent? ev,
  String? token,
  int createdMinutes = 0,
  String? orderId = 'o1',
}) => Ticket(
  id: id,
  code: 'TK-ABC123',
  status: status,
  checkedInAt: status == 'checked_in' ? now : null,
  holderName: 'Ali Khan',
  ticketTypeName: 'General',
  requiresStudentCard: false,
  orderId: orderId,
  createdAt: now.subtract(Duration(minutes: 100 - createdMinutes)),
  event: ev ?? event(),
  qrToken: token,
);

void main() {
  group('isQrTokenForTicket (sanity check only, signature is checked by the server)', () {
    test('accepts this ticket\'s token', () => expect(isQrTokenForTicket(tokenFor(ticketId), ticketId), isTrue));
    test('upper case ticket id works', () {
      expect(isQrTokenForTicket(tokenFor(ticketId), ticketId.toUpperCase()), isTrue);
    });
    test('refuses another ticket\'s token', () {
      expect(isQrTokenForTicket(tokenFor('00000000-0000-4000-8000-000000000000'), ticketId), isFalse);
    });
    test('refuses old rotating T1 tokens and garbage', () {
      expect(isQrTokenForTicket('T1.abc.def.ghi', ticketId), isFalse);
      expect(isQrTokenForTicket('', ticketId), isFalse);
      expect(isQrTokenForTicket('${tokenFor(ticketId)}x', ticketId), isFalse);
    });
  });

  group('what the ticket screen shows', () {
    test('valid with token: QR', () => expect(ticket(token: 'T2.x').display, TicketDisplay.qr));
    test('valid without token: not saved yet', () => expect(ticket().display, TicketDisplay.qrMissing));
    test(
      'used single-entry ticket',
      () => expect(ticket(status: 'checked_in', token: 'T2.x').display, TicketDisplay.used),
    );
    test('festival ticket keeps its QR after the first scan', () {
      expect(ticket(status: 'checked_in', token: 'T2.x', ev: event(sessions: true)).display, TicketDisplay.qr);
    });
    test('cancelled event wins over a valid ticket', () {
      final t = ticket(
        token: 'T2.x',
        ev: event(status: 'cancelled'),
      );
      expect(t.display, TicketDisplay.cancelled);
      expect(t.effectiveStatus, 'cancelled');
    });
  });

  group('which tickets need a QR from the server', () {
    test('valid upcoming ticket without token', () => expect(ticket().needsQrToken(now), isTrue));
    test('already has a token (tokens never change)', () => expect(ticket(token: 'T2.x').needsQrToken(now), isFalse));
    test('used single-entry ticket', () => expect(ticket(status: 'checked_in').needsQrToken(now), isFalse));
    test('used festival ticket', () {
      expect(ticket(status: 'checked_in', ev: event(sessions: true)).needsQrToken(now), isTrue);
    });
    test('ended or cancelled event', () {
      expect(ticket(ev: event(startsInDays: -3)).needsQrToken(now), isFalse);
      expect(ticket(ev: event(status: 'cancelled')).needsQrToken(now), isFalse);
    });
  });

  group('groupTickets (like the web)', () {
    test('upcoming soonest first, past most recent first, booking order inside a group', () {
      final soon = event(id: 'soon', startsInDays: 1);
      final later = event(id: 'later', startsInDays: 5);
      final old = event(id: 'old', startsInDays: -10);
      final older = event(id: 'older', startsInDays: -20);
      final (:upcoming, :past) = groupTickets([
        ticket(id: 'b', ev: later),
        ticket(id: 'second', ev: soon, createdMinutes: 5),
        ticket(id: 'first', ev: soon, createdMinutes: 1),
        ticket(id: 'c', ev: older),
        ticket(id: 'd', ev: old),
      ], now);
      expect(upcoming.map((g) => g.event.id), ['soon', 'later']);
      expect(upcoming.first.tickets.map((t) => t.id), ['first', 'second']);
      expect(past.map((g) => g.event.id), ['old', 'older']);
    });
  });

  group('PendingOrder (same as effectiveStatus in web/lib/queries/orders.ts)', () {
    PendingOrder order({String status = 'awaiting_payment', int holdMinutes = 30, int endsInDays = 2}) => PendingOrder(
      id: 'o9',
      refCode: 'TL-048213',
      status: status,
      totalPaisa: 150000,
      holdExpiresAt: now.add(Duration(minutes: holdMinutes)),
      eventName: 'Qawwali Night',
      eventEndsAt: now.add(Duration(days: endsInDays)),
    );

    test('unpaid hold that ran out is expired and hidden', () {
      final o = order(holdMinutes: -1);
      expect(o.effectiveStatus(now), 'expired');
      expect(o.isActive(now), isFalse);
    });
    test('awaiting payment opens checkout, others the status page', () {
      expect(order().webPath(now), '/checkout/o9');
      expect(order(status: 'under_review', holdMinutes: -1).webPath(now), '/checkout/o9/status');
    });
    test('order for an ended event is hidden', () => expect(order(endsInDays: -1).isActive(now), isFalse));
  });

  group('saved copy on the phone', () {
    final data = MyTickets(
      tickets: [ticket(token: tokenFor(ticketId), ev: event(sessions: true))],
      pendingOrders: [
        PendingOrder(
          id: 'o2',
          refCode: 'TL-000001',
          status: 'under_review',
          totalPaisa: 50000,
          holdExpiresAt: null,
          eventName: 'Talk',
          eventEndsAt: now.add(const Duration(days: 1)),
        ),
      ],
      updatedAt: now,
    );

    test('round trip keeps everything, including the QR token', () {
      final back = MyTickets.fromJson(jsonDecode(jsonEncode(data.toJson())) as Map<String, dynamic>)!;
      final t = back.tickets.single;
      expect(t.qrToken, tokenFor(ticketId));
      expect(t.event.hasSessions, isTrue);
      expect(t.createdAt, data.tickets.single.createdAt);
      expect(back.pendingOrders.single.refCode, 'TL-000001');
      expect(back.pendingOrders.single.holdExpiresAt, isNull);
      expect(back.updatedAt, now);
      expect(back.isOffline, isFalse);
    });
    test('a copy saved in another format version is ignored', () {
      expect(MyTickets.fromJson({...data.toJson(), 'v': 999}), isNull);
    });
    test('byId', () {
      expect(data.byId(ticketId), isNotNull);
      expect(data.byId('nope'), isNull);
    });
  });
}
