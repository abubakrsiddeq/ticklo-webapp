import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_approvals_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_directory_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_fraud_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_home_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_more_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_order_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_orders_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_page.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_society_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_user_screen.dart';

/// M8 (D-141): the admin screens on a small phone, the gate for everyone
/// else, and the rules the screens share with the website.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  final now = DateTime.now().toUtc();
  Profile profile({bool admin = true}) => Profile(
    id: 'me',
    email: 'sana@ticklo.pk',
    fullName: 'Sana Admin',
    phone: null,
    university: null,
    avatarUrl: null,
    deletionRequestedAt: null,
    isAdmin: admin,
  );

  AdminEventRow event({
    String status = 'published',
    bool bookings = true,
    DateTime? paused,
    int days = 3,
    String name = 'Winter Gala 2026',
  }) => AdminEventRow(
    id: 'e-$name',
    name: name,
    slug: 'winter-gala',
    status: status,
    startsAt: now.add(Duration(days: days)),
    endsAt: now.add(Duration(days: days, hours: 4)),
    salesPausedAt: paused,
    salesPausedReason: paused == null ? null : 'Checking accounts',
    orgId: 'o1',
    orgName: 'LUMS Music Society',
    orgSlug: 'lms',
    orders: bookings ? 248 : 0,
    hasBookings: bookings,
  );

  final order = AdminOrderRow(
    id: '11111111-1111-1111-1111-111111111111',
    refCode: '047991',
    status: 'under_review',
    totalPaisa: 240000,
    createdAt: now.subtract(const Duration(hours: 19)),
    buyerName: 'Ahmed Khan',
    buyerEmail: 'ahmed@example.com',
    buyerPhone: '+923004412890',
    eventName: 'Winter Gala 2026',
    ticketCount: 2,
  );

  Future<void> pump(WidgetTester tester, Widget screen, [List<Override> overrides = const [], bool admin = true]) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [profileProvider.overrideWith((ref) async => profile(admin: admin)), ...overrides],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  // The page's vertical list (chip rows scroll sideways).
  final vertical = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  Future<void> scrollTo(WidgetTester tester, Finder f) => tester.scrollUntilVisible(f, 300, scrollable: vertical.first);

  group('rules', () {
    test('order lookup understands ids, references, emails, phones and names', () {
      expect(classifyOrderQuery('  '), isNull);
      expect(classifyOrderQuery('TL-047991'), (kind: OrderQueryKind.ref, value: '047991'));
      expect(classifyOrderQuery('tl47991'), (kind: OrderQueryKind.ref, value: '47991'));
      expect(classifyOrderQuery('Ahmed@Example.com'), (kind: OrderQueryKind.email, value: 'ahmed@example.com'));
      expect(classifyOrderQuery('+92 300 4412890'), (kind: OrderQueryKind.phone, value: '3004412890'));
      expect(classifyOrderQuery(order.id)?.kind, OrderQueryKind.id);
      expect(classifyOrderQuery('Ahmed (Khan)'), (kind: OrderQueryKind.name, value: 'Ahmed Khan'));
    });

    test('event actions follow the website (D-084)', () {
      final t = DateTime.now();
      final live = event();
      expect(live.canPause(t), isTrue);
      expect(live.canCancel(t), isTrue);
      expect(live.canUnpublish, isFalse);
      expect(live.canDelete, isFalse);
      final empty = event(bookings: false);
      expect(empty.canUnpublish, isTrue);
      expect(empty.canDelete, isTrue);
      final past = event(days: -3);
      expect(past.canPause(t), isFalse);
      expect(past.canCancel(t), isFalse);
      final draft = event(status: 'draft', bookings: false);
      expect(draft.canPause(t), isFalse);
      expect(draft.canUnpublish, isFalse);
      expect(draft.canDelete, isTrue);
    });

    test('only failed emails of four kinds with a related id can be sent again', () {
      EmailLogEntry e(String template, {String status = 'failed', String? related = 'x'}) => EmailLogEntry(
        id: 1,
        to: 'a@b.pk',
        template: template,
        status: status,
        createdAt: now,
        relatedId: related,
      );
      expect(e('order-confirmed').canResend, isTrue);
      expect(e('team-decision').canResend, isTrue);
      expect(e('order-confirmed', status: 'sent').canResend, isFalse);
      expect(e('order-confirmed', related: null).canResend, isFalse);
      expect(e('society-status').canResend, isFalse);
    });

    test('society links and reasons use the website rules', () {
      expect(slugProblem('lums-music-society'), isNull);
      expect(slugProblem('LUMS'), isNull);
      expect(slugProblem('a'), isNotNull);
      expect(slugProblem('lums--music'), isNotNull);
      expect(slugProblem('lums music'), isNotNull);
      expect(reasonProblem('ok'), 'Give a reason');
      expect(reasonProblem('Fake screenshot'), isNull);
      expect(reasonProblem('x' * 1001), isNotNull);
    });

    test('audit entries name the decision, the person and the reason', () {
      final e = AuditEntry(
        id: 1,
        action: 'user.suspend',
        createdAt: _epoch,
        actorId: 'a',
        actor: 'Sana',
        details: const {'reason': 'Repeated fake screenshots'},
      );
      expect(e.label, 'Account suspended');
      expect(e.by, 'Sana');
      expect(e.reason, 'Repeated fake screenshots');
      expect(AuditEntry(id: 2, action: 'x', createdAt: _epoch).by, 'system');
      expect(AuditEntry(id: 3, action: 'x', createdAt: _epoch, actorId: 'gone').by, 'Deleted account');
    });

    test('More sections open from website words', () {
      expect(MoreSection.of('logs'), MoreSection.emails);
      expect(MoreSection.of('settings'), MoreSection.banner);
      expect(MoreSection.of('universities'), MoreSection.universities);
      expect(MoreSection.of(null), MoreSection.banner);
    });

    testWidgets('admin pages map to their screens', (tester) async {
      Widget page(String p, {String? id, Map<String, String> q = const {}}) =>
          AdminPage(page: p, id: id, query: q).build(tester.element(find.byType(SizedBox)));
      await tester.pumpWidget(const SizedBox());
      expect(page('approvals'), isA<AdminApprovalsScreen>());
      expect(page('orders', id: order.id), isA<AdminOrderScreen>());
      expect(page('orders', id: 'not-an-id'), isA<AdminOrdersScreen>());
      expect(page('users', id: order.id), isA<AdminUserScreen>());
      expect(page('societies', id: order.id), isA<AdminSocietyScreen>());
      expect((page('users', q: {'filter': 'deletion'}) as AdminDirectoryScreen).filter, 'deletion');
      expect((page('events', q: {'show': 'paused'}) as AdminDirectoryScreen).tab, 'events');
      expect((page('logs') as AdminMoreScreen).section, 'emails');
      expect(page('nope'), isA<AdminHomeScreen>());
    });
  });

  testWidgets('everyone else sees "TickLO team only"', (tester) async {
    await pump(tester, const AdminHomeScreen(), const [], false);
    expect(find.text('TickLO team only'), findsOneWidget);
    expect(find.text('Needs attention'), findsNothing);
  });

  testWidgets('home: what needs attention, this week and today', (tester) async {
    await pump(tester, const AdminHomeScreen(), [
      adminHomeProvider.overrideWith(
        (ref) async => AdminHome(
          overview: const AdminOverview(
            pendingSocieties: 2,
            pendingEvents: 3,
            openDisputes: 1,
            duplicateFlags: 2,
            failedEmails7d: 1,
            users: 1840,
            societies: 42,
            liveEvents: 9,
            ticketsThisWeek: 310,
            eventsThisWeek: 6,
            revenueThisWeekPaisa: 42000000,
          ),
          failedEmails: [
            EmailLogEntry(id: 1, to: 'saad@fast.edu.pk', template: 'order-confirmed', status: 'failed', createdAt: now),
          ],
          deletions: [(id: 'u9', name: 'Bilal', email: 'bilal@example.com', at: now)],
          soon: [(event: event(days: 0), tickets: 248)],
          recent: const [],
        ),
      ),
    ]);
    expect(find.text('Needs attention'), findsOneWidget);
    expect(find.text('Waiting approvals'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('2 societies · 3 events'), findsOneWidget);
    await scrollTo(tester, find.text('Rs 420,000'));
    expect(find.text('310 tickets · 6 events this week'), findsOneWidget);
    await scrollTo(tester, find.text('248 tickets'));
    expect(find.text('Winter Gala 2026'), findsOneWidget);
    await scrollTo(tester, find.text('Bilal'));
  });

  testWidgets('approvals: events and societies with reject reason', (tester) async {
    await pump(tester, const AdminApprovalsScreen(), [
      adminApprovalsProvider.overrideWith(
        (ref) async => AdminApprovals(
          events: [
            PendingEvent(
              id: 'e1',
              slug: 'winter-gala',
              name: 'Winter Gala 2026',
              orgSlug: 'lms',
              orgName: 'LUMS Music Society',
              orgStatus: 'approved',
              startsAt: now.add(const Duration(days: 9)),
              endsAt: now.add(const Duration(days: 9, hours: 4)),
              format: 'single',
              visibility: 'public',
              venue: 'Sports Complex',
              capacity: 300,
              submittedAt: now.subtract(const Duration(hours: 30)),
              ticketTypes: const [(name: 'General', pricePaisa: 120000, quantity: 250, card: true)],
            ),
          ],
          orgs: [
            PendingOrg(
              id: 'o2',
              slug: 'nust-drama',
              name: 'NUST Drama Club',
              type: 'society',
              createdAt: now.subtract(const Duration(hours: 3)),
              university: 'NUST · Islamabad',
              proofPath: 'o2/proof.pdf',
              creator: (name: 'Hira', email: 'hira@nust.edu.pk', phone: '+923001112223'),
              head: (name: 'Hira', phone: '+923001112223', email: 'hira@nust.edu.pk', isSubmitter: true),
            ),
          ],
        ),
      ),
    ]);
    expect(find.text('2 waiting · 1 over 24h'), findsOneWidget);
    expect(find.text('Winter Gala 2026'), findsOneWidget);
    expect(find.text('Waiting 30h'), findsOneWidget);
    await scrollTo(tester, find.text('Approve'));
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Reject Winter Gala 2026?'), findsOneWidget);
    expect(find.text('Reason for rejection'), findsOneWidget);
    await tester.tapAt(const Offset(180, 40));
    await tester.pumpAndSettle();
    await tester.drag(vertical.first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Societies (1)'));
    await tester.pumpAndSettle();
    expect(find.text('NUST Drama Club'), findsOneWidget);
    await scrollTo(tester, find.text('View proof'));
    expect(find.text('Call head'), findsOneWidget);
  });

  testWidgets('fraud: disputes, duplicate flags and repeat rejections', (tester) async {
    await pump(tester, const AdminFraudScreen(), [
      adminFraudProvider.overrideWith(
        (ref) async => AdminFraud(
          disputes: [
            AdminDispute(
              id: 'd1',
              message: 'Society rejected my payment as unclear',
              status: 'open',
              createdAt: now,
              order: order,
            ),
          ],
          flags: [
            DuplicateFlag(
              id: 'p1',
              createdAt: now,
              reasons: const ['transaction_id'],
              order: order,
              transactionId: '42910882',
              orgName: 'LUMS Music Society',
            ),
          ],
          repeat: [
            RepeatRejection(userId: 'u7', count: 4, email: 'usman.k99@gmail.com', phone: '+923221190442', lastAt: now),
          ],
        ),
      ),
    ]);
    expect(find.text('1 disputes · 1 duplicates'), findsOneWidget);
    expect(find.text('Society rejected my payment as unclear'), findsOneWidget);
    expect(find.text('Resolve with note'), findsOneWidget);
    await scrollTo(tester, find.text('Same TID: 42910882'));
    expect(find.text('Inspect'), findsOneWidget);
    await scrollTo(tester, find.text('usman.k99@gmail.com'));
    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();
    expect(find.text('Suspend usman.k99@gmail.com?'), findsOneWidget);
  });

  testWidgets('order: proofs, duplicate warning, actions and tickets', (tester) async {
    final detail = AdminOrderDetail(
      row: order,
      eventName: 'Winter Gala 2026',
      eventSlug: 'winter-gala',
      eventStatus: 'published',
      orgName: 'LUMS Music Society',
      orgSlug: 'lms',
      items: '2x General',
      proofs: [
        AdminProof(
          id: 'p1',
          status: 'pending',
          createdAt: now,
          transactionId: '42910882',
          senderName: 'Ahmed Khan',
          duplicate: true,
          duplicateReasons: const ['transaction_id'],
          duplicateOrders: const [(id: '22222222-2222-2222-2222-222222222222', ref: '048290')],
          screenshotPath: 'x/y.jpg',
        ),
      ],
      tickets: const [],
      audit: const [],
      disputes: const [],
      organizers: const [(name: 'Hamza Ali', role: 'owner', email: null, phone: '+923004412890')],
      buyer: (id: 'u1', name: 'Ahmed Khan', email: 'ahmed@example.com', phone: null, suspended: false),
    );
    await pump(tester, AdminOrderScreen(orderId: order.id), [
      adminOrderProvider.overrideWith((ref, id) async => detail),
    ]);
    expect(find.text('TL-047991'), findsOneWidget);
    expect(find.text('Possible duplicate'), findsOneWidget);
    expect(find.text('Approve payment'), findsOneWidget);
    expect(find.text('Reject payment'), findsOneWidget);
    expect(find.text('Mark refunded'), findsOneWidget);
    expect(find.text('Resend tickets'), findsNothing);
    await scrollTo(tester, find.text('TL-048290'));
    await scrollTo(tester, find.text('Hamza Ali'));
  });

  testWidgets('directory: users, then events with their actions', (tester) async {
    await pump(tester, const AdminDirectoryScreen(), [
      adminUsersProvider.overrideWith(
        (ref, k) async => [
          AdminUserRow(
            id: 'u1',
            createdAt: now,
            name: 'Zainab Tariq',
            email: 'zainab@lums.edu.pk',
            roles: const ['LUMS Music Society (Member)'],
          ),
          AdminUserRow(id: 'u2', createdAt: now, name: 'Usman', suspended: true),
        ],
      ),
      adminEventsProvider.overrideWith(
        (ref, k) async => [event(), event(name: 'Open Mic', bookings: false, paused: now)],
      ),
    ]);
    expect(find.text('Zainab Tariq'), findsOneWidget);
    expect(find.text('LUMS Music Society (Member)'), findsOneWidget);
    expect(find.text('Suspended'), findsWidgets);
    await tester.tap(find.text('Events'));
    await tester.pumpAndSettle();
    expect(find.text('Winter Gala 2026'), findsOneWidget);
    expect(find.text('Live'), findsOneWidget);
    expect(find.text('Pause sales'), findsOneWidget);
    expect(find.text('Sales paused'), findsWidgets);
    expect(find.text('Resume sales'), findsOneWidget);
    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Open Mic?'), findsOneWidget);
    expect(find.text('Type DELETE to confirm'), findsOneWidget);
  });

  testWidgets('more: banner and email logs with Send again', (tester) async {
    await pump(tester, const AdminMoreScreen(section: 'emails'), [
      adminSettingsProvider.overrideWith((ref) async => const SiteSettings()),
      adminEmailsProvider.overrideWith(
        (ref, failed) async => [
          EmailLogEntry(
            id: 7,
            to: 'saad@fast.edu.pk',
            template: 'order-confirmed',
            status: 'failed',
            createdAt: now,
            subject: 'Your tickets',
            error: 'Mailbox full',
            relatedId: 'o1',
          ),
          EmailLogEntry(id: 8, to: 'ali@lums.edu.pk', template: 'payment-instructions', status: 'sent', createdAt: now),
        ],
      ),
    ]);
    expect(find.text('saad@fast.edu.pk'), findsOneWidget);
    expect(find.text('Send again'), findsOneWidget);
    expect(find.text('Mailbox full'), findsOneWidget);
    await tester.tap(find.text('Banner'));
    await tester.pumpAndSettle();
    expect(find.text('Show the banner'), findsOneWidget);
  });
}

final _epoch = DateTime.utc(2026, 12, 1);
