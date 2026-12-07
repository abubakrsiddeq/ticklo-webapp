import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/form_builder_logic.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/presentation/screens/event_details_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/form_builder_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/new_event_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/org_schedule_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/session_editor_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/tickets_screen.dart';

/// M3 (D-136): event creation and setup screens with fake data on a small
/// phone. Layout errors fail the test with the full report.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  const org = Org(id: 'o', slug: 'lms', name: 'LUMS Music Society', status: 'approved', role: 'owner');
  final starts = DateTime.now().add(const Duration(days: 6));
  OrgEvent event({String format = 'festival', String status = 'draft'}) => OrgEvent(
    id: 'e',
    slug: 'aurex',
    name: 'Aurex 2.0',
    status: status,
    format: format,
    startsAt: starts,
    endsAt: starts.add(const Duration(days: 2)),
    visibility: 'public',
    capacity: 500,
    venue: 'LUMS Main Courtyard',
  );

  EditorTicket ticket(
    String id,
    String name, {
    bool all = false,
    List<String> sessions = const [],
    bool booked = false,
    String? reg,
  }) => EditorTicket(
    id: id,
    name: name,
    pricePaisa: 250000,
    quantity: 120,
    requiresCard: !all,
    allSessions: all,
    sessionIds: sessions,
    booked: booked,
    taken: booked ? 18 : 0,
    earlyPricePaisa: all ? 200000 : null,
    earlyUntil: all ? starts.subtract(const Duration(days: 1)) : null,
    registrationFor: reg,
  );

  ScheduleSession session(String id, String name, String kind, {bool pass = false, String? poster, int hour = 19}) =>
      ScheduleSession(
        {
          'id': id,
          'name': name,
          'kind': kind,
          'starts_at': starts.add(Duration(hours: hour)).toUtc().toIso8601String(),
          'ends_at': starts.add(Duration(hours: hour + 2)).toUtc().toIso8601String(),
          'capacity': 180,
          'pass_access': pass,
          'poster_url': poster,
          'listed': true,
          'team_min': kind == 'competition' ? 2 : 1,
          'team_max': kind == 'competition' ? 4 : 1,
          'fee_paisa': kind == 'competition' ? 150000 : 0,
          'fee_mode': 'per_team',
          'form': null,
        },
        taken: 0,
        registered: false,
      );

  final schedule = ScheduleData(
    sessions: [
      session('s1', 'Sufi Night', 'concert', pass: true, poster: 'https://example.com/p.jpg'),
      session('s2', 'AI & Campus Startups', 'talk', hour: 26),
      session('s3', 'Startup Pitch', 'competition', poster: 'https://example.com/c.jpg', hour: 28),
    ],
    tickets: [
      ticket('t1', 'All-Access Festival Pass', all: true, booked: true),
      ticket('t2', 'Sufi Night Entry', sessions: ['s1']),
      ticket('t3', 'Startup Pitch Team', reg: 'Startup Pitch'),
    ],
  );

  const accounts = <EventAccount>[
    (
      account: PaymentAccount(
        id: 'a1',
        kind: 'bank',
        bankName: 'Meezan Bank',
        accountTitle: 'LUMS Music Society',
        accountNumber: '0214-0109283412',
        iban: null,
      ),
      shown: true,
    ),
    (
      account: PaymentAccount(
        id: 'a2',
        kind: 'jazzcash',
        bankName: null,
        accountTitle: 'Zainab Tariq',
        accountNumber: '0300 4128910',
        iban: null,
      ),
      shown: false,
    ),
  ];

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

  testWidgets('new event: kind picker, then the details form', (tester) async {
    await pump(tester, const NewEventScreen(society: 'lms'), [orgProvider.overrideWith((ref, k) async => org)]);
    expect(find.text('What kind of event is this?'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Competition'), 200);
    await tester.tap(find.text('Competition'));
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Event details'), findsOneWidget);
    expect(find.text('Competition · Step 1 of 4'), findsOneWidget);
    // Saving an empty form shows the problems instead of sending it.
    await tester.tap(find.text('Save & continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please check the form.'), findsOneWidget);
    await scrollDown(tester);
  });

  testWidgets('event details (edit) renders the saved event', (tester) async {
    await pump(tester, const EventDetailsScreen.edit(society: 'lms', event: 'aurex'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event(format: 'single'))),
      orgProvider.overrideWith((ref, k) async => org),
      eventFormProvider.overrideWith(
        (ref, id) async => EventForm(
          id: 'e',
          slug: 'aurex',
          name: 'Winter Gala 2026',
          format: 'single',
          status: 'draft',
          startsAt: starts,
          endsAt: starts.add(const Duration(hours: 4)),
          visibility: 'public',
          ticketFields: defaultTicketFields(),
          formLocked: true,
          venue: 'LUMS Main Courtyard, Lahore',
          capacity: 500,
          maxPerOrder: 4,
          posterUrl: 'https://example.com/poster.jpg',
        ),
      ),
    ]);
    expect(find.text('Winter Gala 2026'), findsWidgets);
    await scrollDown(tester);
    expect(find.text('Holder name'), findsOneWidget);
    expect(find.text('Save details'), findsOneWidget);
  });

  testWidgets('form builder: ticket mode adds a question in a sheet', (tester) async {
    await pump(
      tester,
      FormBuilderScreen(
        title: 'Details on each ticket',
        initial: EditableForm(member: defaultTicketFields()),
        ticketMode: true,
      ),
      [],
    );
    expect(find.text('Asked for every ticket holder'), findsOneWidget);
    final chip = find.widgetWithText(ActionChip, 'Dropdown');
    await tester.scrollUntilVisible(chip, 200);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(find.text('Options, one per line'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Your level');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Your level'), findsOneWidget);
  });

  testWidgets('form builder: locked competition form', (tester) async {
    final exp = FormFieldDef(id: 'f_exp', type: 'yes_no', label: 'Have you built an MVP yet?', required: true, hidden: false);
    await pump(
      tester,
      FormBuilderScreen(
        title: 'Registration form',
        initial: EditableForm(
          member: [
            ...defaultMemberFields,
            const FormFieldDef(id: 'f_cnic', type: 'cnic', label: 'CNIC for campus security gate', required: false, hidden: false),
          ],
          team: [
            exp,
            const FormFieldDef(
              id: 'f_deck',
              type: 'file',
              label: 'Upload your pitch deck (PDF)',
              required: true,
              hidden: false,
              showIfField: 'f_exp',
              showIfEquals: 'yes',
            ),
          ],
        ),
        ticketMode: false,
        locked: true,
      ),
      [],
    );
    expect(find.text('People have registered'), findsOneWidget);
    expect(find.text('Use template'), findsNothing);
    await tester.scrollUntilVisible(find.text('Show only if: Have you built an MVP yet? = Yes'), 200);
    await tester.tap(find.text('Preview'));
    await tester.pumpAndSettle();
    final sheet = find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(find.text('About your team'), 200, scrollable: sheet);
  });

  testWidgets('tickets screen groups a festival and opens the add chooser', (tester) async {
    await pump(tester, const TicketsScreen(society: 'lms', event: 'aurex'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      scheduleProvider.overrideWith((ref, id) async => schedule),
      eventAccountsProvider.overrideWith((ref, k) async => accounts),
    ]);
    expect(find.text('Passes & tickets'), findsOneWidget);
    expect(find.text('Passes'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Competition entries'), 200);
    await tester.tap(find.text('+ Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add a ticket: what is it for?'), findsOneWidget);
    await tester.tap(find.text('Festival pass'));
    await tester.pumpAndSettle();
    expect(find.text('All-access pass'), findsOneWidget);
  });

  testWidgets('ticket editor sheet for a booked pass', (tester) async {
    await pump(tester, const TicketsScreen(society: 'lms', event: 'aurex'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      scheduleProvider.overrideWith((ref, id) async => schedule),
      eventAccountsProvider.overrideWith((ref, k) async => accounts),
    ]);
    await tester.tap(find.text('All-Access Festival Pass'));
    await tester.pumpAndSettle();
    expect(find.text('Tickets are already booked'), findsOneWidget);
    await tester.drag(
      find.descendant(of: find.byType(BottomSheet), matching: find.byType(Scrollable)).first,
      const Offset(0, -2000),
    );
    await tester.pump();
  });

  testWidgets('schedule shows days, and what blocks a session', (tester) async {
    await pump(tester, const OrgScheduleScreen(society: 'lms', event: 'aurex'), [
      orgEventProvider.overrideWith((ref, k) async => (org: org, event: event())),
      scheduleProvider.overrideWith((ref, id) async => schedule),
    ]);
    expect(find.text('Sufi Night'), findsOneWidget);
    expect(find.text('Poster missing'), findsOneWidget);
    expect(find.text('No way in'), findsOneWidget);
    expect(find.textContaining('Day 1'), findsOneWidget);
    await scrollDown(tester);
  });

  for (final kind in ['competition', 'workshop']) {
    testWidgets('session editor renders a new $kind', (tester) async {
      await pump(
        tester,
        SessionEditorScreen(org: org, event: event(), data: schedule, startKind: kind),
        [],
      );
      expect(find.text(kind == 'competition' ? 'New competition' : 'New session'), findsOneWidget);
      await scrollDown(tester);
      await tester.tap(find.text(kind == 'competition' ? 'Add competition' : 'Add session'));
      await tester.pumpAndSettle();
      expect(find.text('Please check the form.'), findsOneWidget);
      expect(find.text('Add a poster or banner for this session'), findsOneWidget);
    });
  }

  testWidgets('session editor renders an existing session with its own ticket', (tester) async {
    await pump(
      tester,
      SessionEditorScreen(org: org, event: event(), data: schedule, session: schedule.sessions.first),
      [],
    );
    expect(find.text('Edit Sufi Night'), findsOneWidget);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
    await tester.pump();
    expect(find.text('Sell its own ticket'), findsOneWidget);
    await scrollDown(tester);
  });
}
