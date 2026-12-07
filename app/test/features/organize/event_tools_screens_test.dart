import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/event_ticket_type.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/share_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/event_actions_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/event_day_setup_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/share_event_screen.dart';

/// M4 (D-137): share, event day setup and event actions on a small phone.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const owner = Org(id: 'o', slug: 'lms', name: 'LUMS Music Society', status: 'approved', role: 'owner');
  final starts = DateTime.now().add(const Duration(hours: 3));
  OrgEvent event({String status = 'published', String format = 'single', String id = 'e', String slug = 'winter-gala'}) =>
      OrgEvent(
        id: id,
        slug: slug,
        name: id == 'e' ? 'Winter Gala 2026' : 'Aurex Festival',
        status: status,
        format: format,
        startsAt: starts,
        endsAt: starts.add(const Duration(hours: 5)),
        visibility: 'public',
        capacity: 200,
        venue: 'LUMS Main Courtyard',
      );
  EventHub hub(OrgEvent e, {Org org = owner, int sold = 142}) => EventHub(
    org: org,
    event: e,
    stats: EventStats.fromJson({'capacity': 200, 'checked_in': 0, 'total_tickets': sold}),
    sessions: [
      SessionStats(
        id: 's1',
        name: 'Sufi Night',
        kind: 'concert',
        startsAt: starts,
        capacity: 180,
        taken: 0,
        tickets: 0,
        checkedIn: 0,
        teamsPending: 0,
        teamsPaid: 0,
      ),
    ],
    hasPrinted: true,
    steps: null,
    team: const [
      TeamPerson(userId: 'u1', name: 'Zainab Tariq', role: 'scanner'),
      TeamPerson(userId: 'u2', name: 'Bilal Raza', role: 'scanner'),
      TeamPerson(userId: 'u3', name: 'Hamza Ali', role: 'member'),
    ],
    staff: [
      StaffAssignment(userId: 'u1', expiresAt: starts.add(const Duration(hours: 11)), sessionIds: const []),
      StaffAssignment(userId: 'u2', expiresAt: starts.add(const Duration(hours: 11)), sessionIds: const ['s1']),
    ],
    sessionCount: 0,
  );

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

  Future<void> scrollDown(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pump();
  }

  testWidgets('share event renders the link, message and QR', (tester) async {
    await pump(tester, const ShareEventScreen(society: 'lms', event: 'winter-gala'), [
      orgEventProvider.overrideWith((ref, k) async => (org: owner, event: event())),
      eventPageProvider.overrideWith((ref, id) async => null),
    ]);
    expect(find.text('WhatsApp message'), findsOneWidget);
    expect(find.text('Share on WhatsApp'), findsOneWidget);
    await scrollDown(tester);
    expect(find.text('Full screen stall'), findsOneWidget);
  });

  testWidgets('share event waits for approval on a draft', (tester) async {
    await pump(tester, const ShareEventScreen(society: 'lms', event: 'winter-gala'), [
      orgEventProvider.overrideWith((ref, k) async => (org: owner, event: event(status: 'draft'))),
      eventPageProvider.overrideWith((ref, id) async => null),
    ]);
    expect(find.text('Share after approval'), findsOneWidget);
  });

  testWidgets('event day setup shows gate, desk and volunteers', (tester) async {
    final e = event();
    await pump(tester, const EventDaySetupScreen(society: 'lms', event: 'winter-gala'), [
      eventHubProvider.overrideWith((ref, k) async => hub(e)),
    ]);
    expect(find.text('Gate scanner'), findsOneWidget);
    await scrollDown(tester);
    expect(find.text('Gate volunteers'), findsOneWidget);
    expect(find.text('Door limit'), findsOneWidget);
    await tester.tap(find.text('+ Add from team'));
    await tester.pumpAndSettle();
    expect(find.text('Hamza Ali'), findsOneWidget);
  });

  testWidgets('event actions for a live event (owner can cancel)', (tester) async {
    final e = event();
    await pump(tester, const EventActionsScreen(society: 'lms', event: 'winter-gala'), [
      eventHubProvider.overrideWith((ref, k) async => hub(e)),
      orgHomeProvider.overrideWith(
        (ref, k) async => OrgHome(org: owner, events: [e], glance: const Glance()),
      ),
    ]);
    expect(find.text('Duplicate event'), findsOneWidget);
    await scrollDown(tester);
    expect(find.text('Cancel event & email buyers'), findsOneWidget);
    // Disabled until the name and a reason are typed.
    final button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Cancel event & email buyers'));
    expect(button.onPressed, isNull);
  });

  testWidgets('event actions for a draft can move it into a festival', (tester) async {
    final e = event(status: 'draft');
    final fest = event(id: 'f', slug: 'aurex', format: 'festival');
    await pump(tester, const EventActionsScreen(society: 'lms', event: 'winter-gala'), [
      eventHubProvider.overrideWith((ref, k) async => hub(e, sold: 0)),
      orgHomeProvider.overrideWith(
        (ref, k) async => OrgHome(org: owner, events: [e, fest], glance: const Glance()),
      ),
    ]);
    expect(find.text('Move into a festival'), findsOneWidget);
    await scrollDown(tester);
    expect(find.text('Delete draft'), findsOneWidget);
    expect(find.text('Cancel event'), findsNothing);
  });

  group('share messages (D-091)', () {
    test('the offer follows what is on sale', () {
      expect(shareOffer(const []).kind, OfferKind.info);
      final paid = shareOffer(const [
        (pricePaisa: 50000, remaining: 3, sale: TicketSale.on),
        (pricePaisa: 0, remaining: 3, sale: TicketSale.on),
        (pricePaisa: 80000, remaining: 0, sale: TicketSale.on),
      ]);
      expect((paid.kind, paid.fromPaisa, paid.single), (OfferKind.paid, 50000, false));
      expect(shareOffer(const [(pricePaisa: 0, remaining: 1, sale: TicketSale.on)]).kind, OfferKind.free);
      expect(shareOffer(const [(pricePaisa: 500, remaining: 0, sale: TicketSale.on)]).kind, OfferKind.soldOut);
      expect(shareOffer(const [(pricePaisa: 500, remaining: 9, sale: TicketSale.notStarted)]).kind, OfferKind.soon);
    });

    test('the text has the title, venue, offer and link', () {
      final text = shareText(
        title: 'Winter Gala',
        byline: 'by LMS',
        when: 'Fri, 12 Dec 2026 · 6:30 PM',
        venue: 'Main Courtyard',
        url: 'https://ticklo.example/e/lms/winter-gala',
        offer: const ShareOffer(OfferKind.paid, fromPaisa: 50000, single: true),
        bold: true,
      );
      expect(text.split('\n').first, '🎟️ *Winter Gala*');
      expect(text, contains('📍 Main Courtyard'));
      expect(text, contains('💳 Tickets Rs 500'));
      expect(text.trim().endsWith('winter-gala'), isTrue);
      expect(text.contains('—'), isFalse);
    });

    test('event day messages are Roman Urdu with the link', () {
      final gate = eventDayMessage(gate: true, eventName: 'Gala', url: 'https://x/scan/1');
      expect(gate, contains('GATE'));
      expect(gate, contains('https://x/scan/1'));
      expect(eventDayMessage(gate: false, eventName: 'Gala', url: 'u'), contains('DESK'));
    });
  });
}
