import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_decision.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/report_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/event_report_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_history_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/payment_accounts_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/society_profile_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/team_screen.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_status_card.dart';

/// M5 (D-138): team, payment accounts, society profile, history, report and
/// the suspended society, on a small phone.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  final created = DateTime.now().subtract(const Duration(days: 12));
  Org org({String role = 'owner', String status = 'approved'}) => Org(
    id: 'o',
    slug: 'lms',
    name: 'LUMS Music Society',
    status: status,
    role: role,
    universityId: 'u-lums',
    universityName: 'LUMS (Lahore)',
    socialLinks: const {'linkedin': 'https://linkedin.com/company/lms'},
    createdAt: created,
    suspendedReason: status == 'suspended' ? 'Pending payout verification.' : null,
  );
  final me = User(
    id: 'u1',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01',
  );
  final profile = Profile(
    id: 'u1',
    email: 'hamza@example.com',
    fullName: 'Hamza Ali',
    phone: '+923004412890',
    university: null,
    avatarUrl: null,
    deletionRequestedAt: null,
  );
  final now = DateTime.now();
  SocietyTeam team(Org o) => SocietyTeam(
    org: o,
    people: const [
      TeamPerson(userId: 'u1', name: 'Hamza Ali', role: 'owner'),
      TeamPerson(userId: 'u2', name: 'Bilal Ahmed', role: 'member'),
      TeamPerson(userId: 'u3', name: 'Zain Raza', role: 'scanner'),
    ],
    invites: [
      OrgInvite(
        id: 'i1',
        email: 'usman.ghani@lums.edu.pk',
        role: 'scanner',
        createdAt: now.subtract(const Duration(hours: 2)),
        expiresAt: now.add(const Duration(days: 6)),
      ),
    ],
  );

  Future<void> pump(WidgetTester tester, Widget screen, List<dynamic> overrides) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(me),
          profileProvider.overrideWith((ref) async => profile),
          ...overrides.cast(),
        ],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);

  testWidgets('team for the owner: invite, people, handover', (tester) async {
    await pump(tester, const TeamScreen(society: 'lms'), [
      societyTeamProvider.overrideWith((ref, s) async => team(org())),
    ]);
    expect(find.text('Invite by email'), findsOneWidget);
    expect(find.text('Member'), findsWidgets);
    await scrollTo(tester, find.text('Pending invites (1)'));
    expect(find.text('usman.ghani@lums.edu.pk'), findsOneWidget);
    await scrollTo(tester, find.text('Hamza Ali (You)'));
    expect(find.text('Role'), findsNWidgets(2));
    await scrollTo(tester, find.text('Hand over the society'));
    expect(find.text('Bilal Ahmed (Member)'), findsOneWidget);
    await scrollTo(tester, find.text('Send handover request'));
    final send = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Send handover request'));
    expect(send.onPressed, isNull);
    await scrollTo(tester, find.text('Owners must hand over the society before leaving.'));
  });

  testWidgets('team for a Member: gate volunteers only, can leave', (tester) async {
    final member = org(role: 'member');
    await pump(tester, const TeamScreen(society: 'lms'), [
      societyTeamProvider.overrideWith(
        (ref, s) async => SocietyTeam(org: member, people: team(member).people, invites: const []),
      ),
    ]);
    expect(find.textContaining('Need another Member?'), findsOneWidget);
    expect(find.text('Role'), findsNothing);
    expect(find.text('Hand over the society'), findsNothing);
    await scrollTo(tester, find.text('Leave'));
    final leave = tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Leave'));
    expect(leave.onPressed, isNotNull);
  });

  const meezan = PaymentAccount(
    id: 'a1',
    kind: 'bank',
    bankName: 'Meezan Bank',
    accountTitle: 'LUMS Music Society',
    accountNumber: '0211010488921',
    iban: 'PK48MEZN0002110104889211',
  );
  const easypaisa = PaymentAccount(
    id: 'a2',
    kind: 'easypaisa',
    bankName: null,
    accountTitle: 'Ayesha Khan',
    accountNumber: '03459920144',
    iban: null,
  );

  testWidgets('payment accounts for the owner: switch, edit, add sheet checks', (tester) async {
    final o = org();
    await pump(tester, const PaymentAccountsScreen(society: 'lms'), [
      orgAllAccountsProvider.overrideWith(
        (ref, s) async => (
          org: o,
          accounts: const <OrgAccountRow>[(account: meezan, active: true), (account: easypaisa, active: false)],
        ),
      ),
    ]);
    expect(find.text('Meezan Bank'), findsOneWidget);
    await scrollTo(tester, find.text('Ayesha Khan · Turned off'));
    expect(find.byType(Switch), findsNWidgets(2));
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add an account'), findsOneWidget);
    await tester.tap(find.text('Save account'));
    await tester.pump();
    expect(find.text('Enter the bank name'), findsOneWidget);
    expect(find.text('Enter the account title'), findsOneWidget);
  });

  testWidgets('payment accounts for a Member are read only', (tester) async {
    final o = org(role: 'member');
    await pump(tester, const PaymentAccountsScreen(society: 'lms'), [
      orgAllAccountsProvider.overrideWith(
        (ref, s) async => (org: o, accounts: const <OrgAccountRow>[(account: meezan, active: true)]),
      ),
    ]);
    expect(find.text('Meezan Bank'), findsOneWidget);
    expect(find.byType(Switch), findsNothing);
    expect(find.text('Add'), findsNothing);
  });

  testWidgets('society profile: ambassador code, details and head', (tester) async {
    final o = org();
    await pump(tester, const SocietyProfileScreen(society: 'lms'), [
      societyProfileProvider.overrideWith(
        (ref, s) async => SocietyProfile(
          org: o,
          type: 'society',
          referred: false,
          head: const OrgHead(isSubmitter: true, name: 'Hamza Ali', phone: '+923004412890', email: 'hamza@example.com'),
        ),
      ),
    ]);
    expect(find.text('Campus ambassador code'), findsOneWidget);
    expect(find.text('18 days left'), findsOneWidget);
    expect(find.text('LUMS (Lahore)'), findsOneWidget);
    await scrollTo(tester, find.text('Society head'));
    expect(find.text('Hamza Ali (You)'), findsOneWidget);
    expect(find.text('Save profile'), findsOneWidget);
  });

  testWidgets('society profile hides the code once used', (tester) async {
    await pump(tester, const SocietyProfileScreen(society: 'lms'), [
      societyProfileProvider.overrideWith(
        (ref, s) async => SocietyProfile(
          org: org(role: 'member'),
          type: 'department',
          referred: false,
        ),
      ),
    ]);
    expect(find.text('Campus ambassador code'), findsNothing);
    await scrollTo(tester, find.text('Website (optional)'));
    expect(find.text('Society head'), findsNothing);
  });

  testWidgets('history lists decisions with filters', (tester) async {
    final o = org();
    await pump(tester, const OrgHistoryScreen(society: 'lms'), [
      orgHistoryProvider.overrideWith(
        (ref, q) async => HistoryPage(
          org: o,
          total: 2,
          eventSlugs: const {'e1': 'winter-gala'},
          rows: [
            OrgDecision(
              id: 2,
              action: 'order.reject',
              createdAt: now.subtract(const Duration(hours: 1)),
              actorName: 'Bilal Ahmed',
              eventId: 'e1',
              eventName: 'Winter Gala 2026',
              subject: 'TL-048199',
              extra: 'Zainab Tariq',
              reason: 'Screenshot amount does not match.',
              orderId: 'ord1',
            ),
            OrgDecision(
              id: 1,
              action: 'event.approve',
              createdAt: now.subtract(const Duration(days: 3)),
              actorName: 'TickLO team',
              byTicklo: true,
              eventId: 'e1',
              eventName: 'Winter Gala 2026',
              subject: 'Winter Gala 2026',
            ),
          ],
        ),
      ),
    ]);
    expect(find.text('TickLO reviews'), findsOneWidget);
    expect(find.text('Payment rejected (TL-048199)'), findsOneWidget);
    expect(find.text('Zainab Tariq · Winter Gala 2026'), findsOneWidget);
    expect(find.text('Reason: Screenshot amount does not match.'), findsOneWidget);
    await scrollTo(tester, find.text('Event approved by TickLO'));
    expect(find.text('By the TickLO team'), findsOneWidget);
  });

  testWidgets('report shows money, accounts, orders and sessions', (tester) async {
    final starts = now.add(const Duration(days: 2));
    final e = OrgEvent(
      id: 'e1',
      slug: 'winter-gala',
      name: 'Winter Gala 2026',
      status: 'published',
      format: 'single',
      startsAt: starts,
      endsAt: starts.add(const Duration(hours: 4)),
      visibility: 'public',
      capacity: 300,
    );
    final hub = EventHub(
      org: org(),
      event: e,
      stats: EventStats.fromJson({
        'capacity': 300,
        'checked_in': 219,
        'online_tickets': 213,
        'printed_tickets': 100,
        'printed_sold': 35,
        'printed_comp': 5,
        'printed_cash_paisa': 4200000,
        'printed_revenue_paisa': 4200000,
        'pending_review': 4,
      }),
      sessions: [
        SessionStats(
          id: 's1',
          name: 'Sufi Night',
          kind: 'concert',
          startsAt: starts,
          capacity: 210,
          taken: 200,
          tickets: 200,
          checkedIn: 196,
          teamsPending: 0,
          teamsPaid: 0,
        ),
      ],
      hasPrinted: true,
      steps: null,
      team: const [],
      staff: const [],
      sessionCount: 1,
    );
    final report = ReportData.from(
      [
        ReportOrder(
          id: 'o1',
          refCode: 'TL-1',
          buyerName: 'Zainab',
          buyerPhone: '+923001112223',
          totalPaisa: 240000,
          ticketCount: 2,
          discountPaisa: 0,
          items: const [(name: 'General Entry', quantity: 2, unitPaisa: 120000)],
          account: meezan,
        ),
      ],
      rejected: 6,
      printingCostPaisa: 800000,
    );
    await pump(tester, const EventReportScreen(society: 'lms', event: 'winter-gala'), [
      eventHubProvider.overrideWith((ref, k) async => hub),
      eventReportProvider.overrideWith((ref, id) async => report),
    ]);
    expect(find.text('Net after printing cost'), findsOneWidget);
    expect(find.text('Export CSV'), findsOneWidget);
    expect(find.text('Meezan Bank · 0211010488921'), findsOneWidget);
    await scrollTo(tester, find.text('6 rejected'));
    await scrollTo(tester, find.text('Per-session numbers'));
    await scrollTo(tester, find.text('196 / 210 in'));
  });

  testWidgets('a suspended society lists what still works and what is locked', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: OrgStatusCard(
            org: org(status: 'suspended'),
            onChanged: () async {},
          ),
        ),
      ),
      const [],
    );
    expect(find.text('This society is suspended'), findsOneWidget);
    await scrollTo(tester, find.text('Locked while suspended'));
    expect(find.text('Open gate scanner'), findsOneWidget);
    expect(find.text('Edit payment accounts & team'), findsOneWidget);
  });

  group('history and report logic (D-077, ORG-12)', () {
    test('the chips pick the right actions', () {
      final reviews = historyActions(HistoryFilter.reviews, HistoryResult.all);
      expect(reviews, containsAll(['org.approve', 'event.reject', 'event.submit']));
      expect(reviews, isNot(contains('order.approve')));
      expect(historyActions(HistoryFilter.teams, HistoryResult.approved), ['team.approve', 'ambassador.approve']);
      expect(
        historyActions(HistoryFilter.all, HistoryResult.all, forEvent: true).any((a) => a.startsWith('org.')),
        isFalse,
      );
      expect(cleanHistorySearch(' TL-(04)  "x" '), 'TL- 04 x');
    });

    test('report sums by account and type, discounts apart', () {
      ReportOrder o(String id, int total, {PaymentAccount? acc, int discount = 0, String? promo}) => ReportOrder(
        id: id,
        refCode: 'TL-$id',
        buyerName: 'B $id',
        buyerPhone: '',
        totalPaisa: total,
        ticketCount: 1,
        discountPaisa: discount,
        items: [(name: total == 0 ? 'Free pass' : 'General', quantity: 1, unitPaisa: total + discount)],
        account: acc,
        promoCode: promo,
      );
      final r = ReportData.from([
        o('1', 100000, acc: meezan),
        o('2', 80000, acc: easypaisa, discount: 20000, promo: 'EARLY'),
        o('3', 120000, acc: meezan),
        o('4', 0),
      ]);
      expect(r.totalPaisa, 300000);
      expect(r.discountPaisa, 20000);
      expect(r.byAccount.first, (name: 'Meezan Bank · 0211010488921', kind: 'bank', count: 2, amountPaisa: 220000));
      expect(r.byAccount.last.kind, 'free');
      expect(r.byType.firstWhere((t) => t.name == 'General').amountPaisa, 320000);
      expect((r.promoOrders, r.promoDiscountPaisa, r.freeOrders), (1, 20000, 1));
      final csv = reportCsv(r);
      expect(csv.startsWith('﻿Order,Buyer'), isTrue);
      expect(csv, contains('TOTAL,,,,4,3000.00,200.00'));
      expect(csv.contains('—'), isFalse);
    });

    test('csv cells cannot become formulas', () {
      expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
      expect(csvCell('a,b'), '"a,b"');
      expect(csvCell('say "hi"'), '"say ""hi"""');
      expect(csvCell(null), '');
    });
  });
}
