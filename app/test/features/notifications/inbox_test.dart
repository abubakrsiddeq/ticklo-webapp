import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/account/domain/decision.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';
import 'package:ticklo/features/notifications/data/inbox_repository.dart';
import 'package:ticklo/features/notifications/domain/inbox.dart';
import 'package:ticklo/features/notifications/presentation/notifications_screen.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';
import 'package:ticklo/features/tickets/domain/ticket_event.dart';

/// M9 (D-142): the notifications inbox made from what the app already reads.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  // 3 PM in Pakistan (10:00 UTC), so "tomorrow" is clear.
  final now = DateTime.utc(2026, 12, 8, 10);

  Decision decision(int id, String action, {String? reason, int hoursAgo = 2, String? orderId = 'o9'}) => Decision(
    id: id,
    action: action,
    createdAt: now.subtract(Duration(hours: hoursAgo)),
    decidedBy: 'LUMS Music Society',
    byTicklo: false,
    subject: action.startsWith('team.') ? 'TechTitans' : 'TL-048213',
    extra: action.startsWith('team.') ? 'Speed Coding' : '2 tickets',
    reason: reason,
    amountPaisa: 240000,
    orderId: action.startsWith('team.') ? null : orderId,
    eventName: 'Winter Gala 2026',
  );

  final tickets = MyTickets(
    updatedAt: now,
    pendingOrders: [
      PendingOrder(
        id: 'p1',
        refCode: 'TL-048300',
        status: 'awaiting_payment',
        totalPaisa: 240000,
        holdExpiresAt: now.add(const Duration(minutes: 10)),
        eventName: 'Winter Gala 2026',
        eventEndsAt: now.add(const Duration(days: 9)),
      ),
      PendingOrder(
        id: 'p2',
        refCode: 'TL-048301',
        status: 'awaiting_payment',
        totalPaisa: 120000,
        holdExpiresAt: now.subtract(const Duration(minutes: 1)),
        eventName: 'Open Mic',
        eventEndsAt: now.add(const Duration(days: 9)),
      ),
    ],
    tickets: [
      for (final (id, days) in [('t1', 1), ('t2', 1), ('t3', 6)])
        Ticket(
          id: id,
          code: 'TK-$id',
          status: 'valid',
          checkedInAt: null,
          holderName: null,
          ticketTypeName: 'General',
          requiresStudentCard: true,
          orderId: 'o1',
          createdAt: now,
          event: TicketEvent(
            id: days == 1 ? 'e1' : 'e3',
            name: days == 1 ? 'Sufi Night' : 'Spring Fest',
            venue: null,
            startsAt: now.add(Duration(days: days, hours: 4)),
            endsAt: now.add(Duration(days: days, hours: 8)),
            status: 'published',
            posterUrl: null,
            societyName: 'LUMS Music Society',
            hasSessions: false,
          ),
        ),
    ],
  );

  List<InboxItem> all() => buildInbox(
    now: now,
    tickets: tickets,
    decisions: [
      decision(1, 'order.approve', hoursAgo: 1),
      decision(2, 'order.reject', reason: 'Amount did not match', hoursAgo: 50),
      decision(3, 'team.approve', hoursAgo: 52),
    ],
    waitlist: [
      WaitlistEntry(
        id: 'w1',
        status: 'offered',
        position: 1,
        offerExpiresAt: now.add(const Duration(minutes: 30)),
        ticketTypeId: 'tt',
        sessionId: null,
        targetName: 'General',
        eventName: 'Sufi Night',
      ),
      const WaitlistEntry(
        id: 'w2',
        status: 'waiting',
        position: 4,
        offerExpiresAt: null,
        ticketTypeId: 'tt',
        sessionId: null,
        targetName: 'VIP',
        eventName: 'Sufi Night',
      ),
    ],
    payments: [
      (
        orgSlug: 'lms',
        eventSlug: 'winter-gala',
        eventName: 'Winter Gala 2026',
        count: 4,
        totalPaisa: 960000,
        latest: now.subtract(const Duration(minutes: 35)),
      ),
    ],
    sentBack: [
      (
        orgSlug: 'lms',
        eventSlug: 'qawwali',
        eventName: 'Qawwali Night',
        note: 'Add your Meezan Bank IBAN.',
        at: now.subtract(const Duration(days: 4)),
      ),
    ],
    admin: (societies: 1, events: 2, disputes: 0),
  );

  group('inbox rules', () {
    test('live lines first, then newest; ended holds and plain waitlist places left out', () {
      final items = all();
      expect(items.takeWhile((i) => i.live).map((i) => i.kind).toSet(), {
        InboxKind.hold,
        InboxKind.waitlist,
        InboxKind.payments,
        InboxKind.adminReview,
      });
      final rest = items.skipWhile((i) => i.live).toList();
      for (var i = 1; i < rest.length; i++) {
        expect(rest[i - 1].at.isAfter(rest[i].at) || rest[i - 1].at == rest[i].at, isTrue);
      }
      expect(items.where((i) => i.kind == InboxKind.hold), hasLength(1));
      expect(items.where((i) => i.kind == InboxKind.waitlist), hasLength(1));
    });

    test('the words follow design 120', () {
      final items = all();
      final hold = items.firstWhere((i) => i.kind == InboxKind.hold);
      expect(hold.title, 'Hold ends in 10 minutes');
      expect(hold.body, 'Pay Rs 2,400 and upload proof now to keep your Winter Gala 2026 seats.');
      expect(hold.link, '/order/p1');
      final ok = items.firstWhere((i) => i.key == 'd:1');
      expect(ok.title, 'Payment approved');
      expect(ok.body, 'Order TL-048213 is confirmed, so open your QR pass for entry.');
      final no = items.firstWhere((i) => i.key == 'd:2');
      expect(no.kind, InboxKind.rejected);
      expect(no.body, startsWith('Amount did not match on TL-048213'));
      final team = items.firstWhere((i) => i.key == 'd:3');
      expect(team.title, 'Team accepted');
      expect(team.link, '/account/history');
      final pay = items.firstWhere((i) => i.kind == InboxKind.payments);
      expect(pay.title, '4 payments to check');
      expect(pay.link, '/org/lms/events/winter-gala/payments');
      expect(items.firstWhere((i) => i.kind == InboxKind.waitlist).body, contains('within 30 minutes'));
      expect(items.firstWhere((i) => i.kind == InboxKind.adminReview).title, '3 requests to review');
      expect(items.firstWhere((i) => i.kind == InboxKind.sentBack).body, 'Add your Meezan Bank IBAN. Then send Qawwali Night again.');
    });

    test('an event tomorrow shows once, a later one not at all', () {
      final soon = all().where((i) => i.kind == InboxKind.eventSoon).toList();
      expect(soon, hasLength(1));
      expect(soon.single.title, 'Event tomorrow');
      expect(soon.single.body, 'Sufi Night starts at 7:00 PM; bring your student card.');
      expect(soon.single.link, '/ticket/t1');
    });

    test('read: a time for normal lines, keys for live ones', () {
      final items = all();
      expect(const InboxRead().unread(items), items.length);
      final read = InboxRead(at: now, liveKeys: {for (final i in items) if (i.live) i.key});
      expect(read.unread(items), 0);
      // 2 more proofs arrive: a new live key, so it is new again.
      final more = buildInbox(
        now: now,
        payments: [
          (orgSlug: 'lms', eventSlug: 'winter-gala', eventName: 'Winter Gala 2026', count: 6, totalPaisa: 1, latest: now),
        ],
      );
      expect(read.unread(more), 1);
    });

    test('short times', () {
      expect(shortAgo(now.subtract(const Duration(seconds: 20)), now), 'now');
      expect(shortAgo(now.subtract(const Duration(minutes: 18)), now), '18m');
      expect(shortAgo(now.subtract(const Duration(hours: 3)), now), '3h');
      expect(shortAgo(now.subtract(const Duration(days: 2)), now), '2d');
    });
  });

  group('screen', () {
    late AppPrefs prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = AppPrefs(await SharedPreferences.getInstance());
    });

    final me = User(id: 'u1', appMetadata: const {}, userMetadata: const {}, aud: 'authenticated', createdAt: '2026-01-01');

    Future<void> pump(WidgetTester tester, List<InboxItem> items, {User? user}) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appPrefsProvider.overrideWithValue(prefs),
            currentUserProvider.overrideWithValue(user),
            inboxProvider.overrideWith((ref) async => items),
          ],
          child: MaterialApp(theme: buildTheme(Brightness.light), home: const NotificationsScreen()),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('lines, filters and mark all read', (tester) async {
      await pump(tester, all(), user: me);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Hold ends in 10 minutes'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('Organizer'), findsOneWidget);
      expect(find.text('TickLO team'), findsOneWidget);
      await tester.ensureVisible(find.text('Organizer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Organizer'));
      await tester.pumpAndSettle();
      expect(find.text('Hold ends in 10 minutes'), findsNothing);
      expect(find.text('4 payments to check'), findsOneWidget);
      await tester.tap(find.text('Mark all read'));
      await tester.pumpAndSettle();
      expect(prefs.inboxReadAt, isNotNull);
      expect(prefs.inboxSeenLive, contains('pay:lms/winter-gala:4'));
    });

    testWidgets('empty inbox', (tester) async {
      await pump(tester, const [], user: me);
      expect(find.text('No notifications yet'), findsOneWidget);
      expect(find.text('Explore events'), findsOneWidget);
    });

    testWidgets('logged out', (tester) async {
      await pump(tester, const []);
      expect(find.text('Log in to see your notifications'), findsOneWidget);
    });
  });
}
