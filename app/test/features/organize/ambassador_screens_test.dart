import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/organize/data/ambassadors_repository.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassador_add_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassador_settings_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/ambassadors_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/promo_codes_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/rewards_given_screen.dart';

/// M6 (D-139): ambassadors, program settings, add & applications, promo codes
/// and rewards given, on a small phone.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const org = Org(id: 'o', slug: 'lms', name: 'LUMS Music Society', status: 'approved', role: 'owner');
  final now = DateTime.now();
  final starts = now.add(const Duration(days: 5));
  final event = OrgEvent(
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

  AmbassadorData data({List<AmbassadorRow>? rows, List<PromoRow>? promos}) => AmbassadorData(
    org: org,
    event: event,
    rows:
        rows ??
        const [
          AmbassadorRow(
            sellerId: 's1',
            name: 'Ayesha Khan',
            refCode: 'AYESHA',
            phone: '+923001234567',
            userId: 'u9',
            clicks: 214,
            onlineTickets: 18,
            paperSold: 8,
            creditedTickets: 24,
            creditedRevenuePaisa: 2880000,
            rewardPaisa: 280000,
            paidPaisa: 150000,
            maxOrdersSamePhone: 3,
            rank: 1,
          ),
          AmbassadorRow(
            sellerId: 's2',
            name: 'Ali Raza',
            refCode: 'ALI',
            onlineTickets: 14,
            paperSold: 5,
            creditedTickets: 17,
            creditedRevenuePaisa: 2040000,
            rewardPaisa: 220000,
            paidPaisa: 100000,
            rank: 2,
          ),
        ],
    settings: const ReferralSettings(
      rewardType: 'fixed',
      rewardValue: 10000,
      discountType: 'percent',
      discountValue: 10,
      milestones: [(tickets: 10, reward: 'Rs 500 bonus'), (tickets: 25, reward: 'Free VIP Pass')],
    ),
    promos:
        promos ??
        [
          const PromoRow(id: 'p1', code: 'EARLYLUMS', discountType: 'percent', discountValue: 15, maxUses: 50, uses: 32),
          const PromoRow(id: 'p2', code: 'GROUP4', discountType: 'fixed', discountValue: 50000, minTickets: 4),
        ],
    payouts: [
      Payout(id: 'y1', sellerId: 's1', amountPaisa: 150000, createdAt: now, note: 'JazzCash'),
      Payout(id: 'y2', sellerId: 's2', amountPaisa: 0, createdAt: now, note: '2 free VIP passes'),
    ],
    applications: [
      AmbassadorApplication(
        id: 'a1',
        name: 'Zainab Tariq',
        status: 'pending',
        createdAt: now,
        phone: '+923018841209',
        university: 'LUMS',
        message: 'I manage two hostel WhatsApp groups.',
        pastEvents: 1,
        pastTickets: 11,
      ),
    ],
    team: const [TeamPerson(userId: 'u2', name: 'Bilal Ahmed', role: 'member')],
    ticketTypes: const [(id: 't1', name: 'Early Bird'), (id: 't2', name: 'General')],
  );

  Future<void> pump(WidgetTester tester, Widget screen, AmbassadorData d) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [ambassadorDataProvider.overrideWith((ref, k) async => d)],
        child: MaterialApp(theme: buildTheme(Brightness.light), home: screen),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) =>
      tester.scrollUntilVisible(f, 300, scrollable: find.byType(Scrollable).first);

  testWidgets('ambassadors: numbers, ranked cards, flags', (tester) async {
    await pump(tester, const AmbassadorsScreen(society: 'lms', event: 'winter-gala'), data());
    expect(find.text('Add & apps (1)'), findsOneWidget);
    expect(find.text('Tickets brought'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    await scrollTo(tester, find.text('AYESHA'));
    await scrollTo(tester, find.text('Send link on WhatsApp'));
    expect(find.textContaining('same phone number'), findsOneWidget);
    expect(find.textContaining('1 / 2 milestones hit'), findsOneWidget);
  });

  testWidgets('ambassadors empty state', (tester) async {
    await pump(tester, const AmbassadorsScreen(society: 'lms', event: 'winter-gala'), data(rows: const []));
    await scrollTo(tester, find.text('Add an ambassador'));
  });

  testWidgets('program settings: reward, discount, milestones, checks', (tester) async {
    await pump(tester, const AmbassadorSettingsScreen(society: 'lms', event: 'winter-gala'), data());
    expect(find.text('Ambassador reward'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '100'), '');
    await tester.tap(find.text('Save settings'));
    await tester.pumpAndSettle();
    expect(find.text('Rupees'), findsOneWidget);
    await scrollTo(tester, find.text('25 tickets counted'));
    expect(find.text('Free VIP Pass'), findsOneWidget);
  });

  testWidgets('add & applications: accept, add form, codes', (tester) async {
    await pump(tester, const AmbassadorAddScreen(society: 'lms', event: 'winter-gala'), data());
    expect(find.text('Zainab Tariq'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    expect(find.textContaining('brought 11 tickets'), findsOneWidget);
    await scrollTo(tester, find.text('Add ambassador'));
    await tester.ensureVisible(find.text('Add ambassador'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add ambassador'));
    await tester.pump();
    expect(find.text('Choose a team member'), findsOneWidget);
    await scrollTo(tester, find.text('Edit an existing code'));
  });

  testWidgets('promo codes: used codes have no edit, new code checks', (tester) async {
    await pump(tester, const PromoCodesScreen(society: 'lms', event: 'winter-gala'), data());
    expect(find.text('EARLYLUMS'), findsOneWidget);
    expect(find.textContaining('32 / 50 uses'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.byType(Switch), findsNWidgets(2));
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    final sheet = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('Create promo code'), 300, scrollable: sheet);
    await tester.tap(find.text('Create promo code'));
    await tester.pump();
    await tester.scrollUntilVisible(find.text('Use 3 to 16 letters or digits'), -300, scrollable: sheet);
  });

  testWidgets('rewards given: totals, give buttons, entries', (tester) async {
    await pump(tester, const RewardsGivenScreen(society: 'lms', event: 'winter-gala'), data());
    expect(find.text('Rs 5,000'), findsOneWidget);
    expect(find.text('Give Rs 1,300'), findsOneWidget);
    await scrollTo(tester, find.text('Gift'));
    await tester.tap(find.text('Give Rs 1,300'));
    await tester.pumpAndSettle();
    expect(find.text('Log reward given'), findsOneWidget);
    expect(find.widgetWithText(TextField, '1300'), findsOneWidget);
  });

  group('ambassador logic (D-043)', () {
    test('labels, due and milestones match the website', () {
      expect(discountLabel('percent', 10), '10% off');
      expect(discountLabel('fixed', 10000), 'Rs 100 off each ticket');
      expect(discountLabel('none', 5), isNull);
      expect(rewardLabel('fixed', 5000), 'Rs 50 per ticket');
      expect(rewardDue(100, 300), 0);
      final m = milestoneProgress(const [(tickets: 25, reward: 'B'), (tickets: 10, reward: 'A')], 12);
      expect((m.reached.length, m.next?.reward, m.left), (1, 'B', 13));
    });

    test('codes, numbers and the WhatsApp invite', () {
      expect(normalizeCode('ali-10 '), 'ALI10');
      expect(isValidCode('AB'), isFalse);
      expect(whatsappNumber('0300 1234567'), '923001234567');
      expect(whatsappNumber('+92 300 1234567'), '923001234567');
      expect(whatsappNumber('abc'), '');
      final url = ambassadorInviteWhatsApp(
        name: 'Ayesha',
        phone: '+923001234567',
        eventName: 'Gala',
        link: 'https://x/e/a/b?ref=AYESHA',
        code: 'AYESHA',
      );
      expect(url.toString(), startsWith('https://wa.me/923001234567?text='));
      expect(Uri.decodeComponent(url.query), contains('Aap ka code: AYESHA'));
    });
  });
}
