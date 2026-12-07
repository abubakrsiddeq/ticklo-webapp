import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/organize/data/attendees_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/payments_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/screens/attendees_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_hub_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_home_view.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_review_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/payments_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/register_society_screen.dart';

/// Renders the organizer screens with fake data on a small phone, so layout
/// mistakes (overflow, unbounded sizes) fail here instead of on a device: any
/// layout error not taken by the test fails it with the full report.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const org = Org(id: 'o', slug: 'lms', name: 'LUMS Music Society', status: 'approved', role: 'owner');
  final starts = DateTime.now().add(const Duration(days: 6));
  OrgEvent event({String status = 'published'}) => OrgEvent(
    id: 'e',
    slug: 'winter-gala',
    name: 'Winter Gala 2026',
    status: status,
    format: 'festival',
    startsAt: starts,
    endsAt: starts.add(const Duration(hours: 5)),
    visibility: 'public',
    capacity: 200,
    venue: 'LUMS Main Courtyard',
  );
  final stats = EventStats.fromJson({
    'capacity': 200,
    'checked_in': 0,
    'total_tickets': 142,
    'online_tickets': 124,
    'printed_sold': 18,
    'pending_review': 4,
    'collected_paisa': 12690000,
    'printed_cash_paisa': 2160000,
    'by_type': [
      {'ticket_type_id': 'a', 'name': 'Early Bird', 'quantity': 80, 'sold': 80},
      {'ticket_type_id': 'b', 'name': 'General Entry (Online) with a long name', 'quantity': 80, 'sold': 44, 'held': 3},
    ],
  });
  EventHub hub(OrgEvent e, {List<SetupStep>? steps}) => EventHub(
    org: org,
    event: e,
    stats: stats,
    sessions: [
      SessionStats(
        id: 's',
        name: 'Sufi Night',
        kind: 'night',
        startsAt: starts,
        capacity: 180,
        taken: 150,
        tickets: 150,
        checkedIn: 0,
        teamsPending: 0,
        teamsPaid: 0,
      ),
    ],
    hasPrinted: true,
    steps: steps,
    team: const [],
    staff: const [],
    sessionCount: 1,
  );
  PayOrder order(String id, {bool dup = false}) => PayOrder.fromRow({
    'id': id,
    'ref_code': 'TL-0482$id',
    'status': 'under_review',
    'total_paisa': 240000,
    'ticket_count': 2,
    'buyer_name': 'Zainab Tariq',
    'buyer_phone': '+923001234567',
    'created_at': DateTime.now().subtract(const Duration(minutes: 20)).toIso8601String(),
    'submitted_at': DateTime.now().subtract(const Duration(minutes: 14)).toIso8601String(),
    'order_items': [
      {
        'quantity': 2,
        'ticket_types': {'name': 'Early Bird'},
      },
    ],
    'payment_proofs': [
      {
        'id': 'p$id',
        'status': 'pending',
        'created_at': DateTime.now().toIso8601String(),
        'transaction_id': '884210931',
        'sender_name': 'Zainab Tariq',
        'is_possible_duplicate': dup,
        'duplicate_order_ids': dup ? ['x'] : [],
        'duplicate_reasons': dup ? ['transaction_id'] : [],
        'payment_accounts': {'kind': 'bank', 'bank_name': 'Meezan Bank', 'account_number': '0123 0214'},
      },
    ],
  });

  Future<void> pump(WidgetTester tester, Widget screen, List<dynamic> overrides) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...overrides.cast()],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  for (final status in ['draft', 'pending_review', 'published', 'cancelled']) {
    testWidgets('event hub renders when $status', (tester) async {
      final e = event(status: status);
      final steps = status == 'draft' || status == 'pending_review'
          ? const [
              SetupStep(key: 'details', label: 'Event details', detail: 'Name', done: true, page: 'details'),
              SetupStep(key: 'tickets', label: 'Passes & tickets', detail: 'Add a pass', done: false, page: 'tickets'),
            ]
          : null;
      await pump(tester, const EventHubScreen(society: 'lms', event: 'winter-gala'), [
        orgEventProvider.overrideWith((ref, k) async => (org: org, event: e)),
        eventHubProvider.overrideWith((ref, k) async => hub(e, steps: steps)),
      ]);
      expect(find.text('Winter Gala 2026'), findsWidgets);
      await tester.drag(find.byType(ListView).first, const Offset(0, -2000));
      await tester.pump();
    });
  }

  testWidgets('payments list renders with a duplicate', (tester) async {
    await pump(tester, const PaymentsScreen(society: 'lms', event: 'winter-gala'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      paymentCountsProvider.overrideWith(
        (ref, k) async => {PayTab.review: 2, PayTab.approved: 136, PayTab.rejected: 4, PayTab.waiting: 1},
      ),
      paymentsProvider.overrideWith((ref, k) async => [order('1'), order('2', dup: true)]),
    ]);
    expect(find.text('Start checking queue (2)'), findsOneWidget);
    expect(find.text('Duplicate'), findsOneWidget);
  });

  testWidgets('payment review renders the queue and duplicate warning', (tester) async {
    await pump(tester, const PaymentReviewScreen(society: 'lms', event: 'winter-gala', orderId: '2'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      paymentsProvider.overrideWith((ref, k) async => [order('1'), order('2', dup: true)]),
      proofImagesProvider.overrideWith((ref, k) async => (screenshot: null, card: null)),
      duplicatesProvider.overrideWith((ref, k) async => const <DuplicateMatch>[]),
    ]);
    expect(find.text('2 of 2 to check'), findsOneWidget);
    expect(find.text('Possible duplicate proof'), findsOneWidget);
    expect(find.text('Approve anyway'), findsOneWidget);
  });

  testWidgets('attendees list renders and filters', (tester) async {
    final now = DateTime.now();
    await pump(tester, const AttendeesScreen(society: 'lms', event: 'winter-gala'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      attendeesProvider.overrideWith(
        (ref, k) async => [
          OrgAttendee(
            id: '1',
            code: 'TKL-8821',
            name: 'Zainab Tariq',
            type: 'Early Bird',
            requiresCard: false,
            status: 'checked_in',
            source: 'online',
            createdAt: now,
            checkedInAt: now,
          ),
          OrgAttendee(
            id: '2',
            code: 'Q1',
            name: 'Hamza Sheikh',
            type: 'General Entry',
            requiresCard: false,
            status: 'valid',
            source: 'printed',
            createdAt: now,
            serial: 'QWL-0042',
          ),
        ],
      ),
    ]);
    expect(find.text('Attendees (2)'), findsOneWidget);
    await tester.ensureVisible(find.text('Paper'));
    await tester.pump();
    await tester.tap(find.text('Paper'));
    await tester.pump();
    expect(find.text('Zainab Tariq'), findsNothing);
    expect(find.text('Hamza Sheikh'), findsOneWidget);
  });

  final profile = Profile(
    id: 'u',
    email: 'ali@example.com',
    fullName: 'Ali Raza',
    phone: '+923001234567',
    university: null,
    avatarUrl: null,
    deletionRequestedAt: null,
  );

  for (final live in [false, true]) {
    testWidgets('organize home renders (ever live: $live)', (tester) async {
      final events = [event(status: live ? 'published' : 'draft'), event(status: 'pending_review')];
      await pump(tester, const OrgHomeView(slug: 'lms', inTab: true), [
        orgHomeProvider.overrideWith(
          (ref, k) async => OrgHome(
            org: org,
            events: events,
            glance: const Glance(onlinePaisa: 12690000, paperCashPaisa: 2160000, sold: 142, live: 1, pending: 4),
          ),
        ),
        profileProvider.overrideWith((ref) async => profile),
        myInvitesProvider.overrideWith((ref) async => const <TeamInvite>[]),
        myTransfersProvider.overrideWith((ref) async => const <OwnerTransferRequest>[]),
        myOrgsProvider.overrideWith((ref) async => const [org]),
      ]);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -2000));
      await tester.pump();
    });
  }

  testWidgets('register a society renders step 1', (tester) async {
    await pump(tester, const RegisterSocietyScreen(), [profileProvider.overrideWith((ref) async => profile)]);
  });
}
