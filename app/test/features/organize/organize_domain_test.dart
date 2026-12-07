import 'package:flutter_test/flutter_test.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/organize/data/attendees_repository.dart';
import 'package:ticklo/features/organize/data/event_setup_repository.dart';
import 'package:ticklo/features/organize/data/payments_repository.dart';
import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/form_builder_logic.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/org_logic.dart';
import 'package:ticklo/features/organize/domain/session_logic.dart';
import 'package:ticklo/features/organize/presentation/screens/attendee_detail_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/payments_screen.dart';
import 'package:ticklo/features/organize/presentation/screens/tickets_screen.dart';

OrgEvent ev({
  String status = 'published',
  String format = 'single',
  required DateTime starts,
  int pending = 0,
  SetupCounts setup = const SetupCounts(),
}) => OrgEvent(
  id: 'e1',
  slug: 'gala',
  name: 'Gala',
  status: status,
  format: format,
  startsAt: starts,
  endsAt: starts.add(const Duration(hours: 4)),
  visibility: 'public',
  capacity: 100,
  pending: pending,
  setup: setup,
);

void main() {
  final now = DateTime.utc(2026, 12, 8, 12);

  group('eventStage (lib/org-nav.ts)', () {
    test('by status and time', () {
      expect(eventStage(ev(status: 'draft', starts: now.add(const Duration(days: 5))), now), EventStage.setup);
      expect(eventStage(ev(status: 'rejected', starts: now.add(const Duration(days: 5))), now), EventStage.setup);
      expect(
        eventStage(ev(status: 'pending_review', starts: now.add(const Duration(days: 5))), now),
        EventStage.review,
      );
      expect(eventStage(ev(starts: now.add(const Duration(days: 5))), now), EventStage.selling);
      expect(eventStage(ev(starts: now.add(const Duration(hours: 20))), now), EventStage.eventDay);
      expect(eventStage(ev(starts: now.subtract(const Duration(days: 2))), now), EventStage.ended);
      expect(eventStage(ev(status: 'cancelled', starts: now), now), EventStage.cancelled);
    });
  });

  group('setupSteps (lib/queries/setup.ts)', () {
    test('single event: tickets then payment account then submit', () {
      final steps = setupSteps(
        format: 'single',
        status: 'draft',
        types: [(id: 't1', pricePaisa: 50000, allSessions: false, forRegistration: false)],
        sessions: const [],
        accounts: 0,
        opened: const {},
      );
      expect(steps.map((s) => s.key), ['details', 'tickets', 'payment', 'submit']);
      expect(steps[1].done, isTrue);
      expect(steps[2].done, isFalse);
      expect(steps[2].detail, 'Choose where buyers send money');
      expect(steps[3].done, isFalse);
    });

    test('free events do not need an account', () {
      final steps = setupSteps(
        format: 'single',
        status: 'pending_review',
        types: [(id: 't1', pricePaisa: 0, allSessions: false, forRegistration: false)],
        sessions: const [],
        accounts: 0,
        opened: const {},
      );
      expect(steps[2].done, isTrue);
      expect(steps[3].detail, 'Waiting for TickLO');
      expect(steps[3].done, isTrue);
    });

    test('festival: a session nobody can get into sends you to the schedule', () {
      final steps = setupSteps(
        format: 'festival',
        status: 'draft',
        types: [(id: 't1', pricePaisa: 0, allSessions: false, forRegistration: false)],
        sessions: [(id: 's1', kind: 'workshop', passAccess: false), (id: 's2', kind: 'night', passAccess: true)],
        accounts: 0,
        opened: {'s1'},
      );
      final tickets = steps.firstWhere((s) => s.key == 'tickets');
      expect(tickets.done, isFalse);
      expect(tickets.detail, '1 session with no way in yet');
      expect(tickets.page, 'schedule');
    });

    test('competition: audience tickets are optional', () {
      final steps = setupSteps(
        format: 'competition',
        status: 'draft',
        types: const [],
        sessions: [(id: 'c1', kind: 'competition', passAccess: false)],
        accounts: 0,
        opened: const {},
      );
      expect(steps.firstWhere((s) => s.key == 'competition').done, isTrue);
      expect(steps.firstWhere((s) => s.key == 'tickets').optional, isTrue);
    });
  });

  test('dashboardTasks puts payments first', () {
    final tasks = dashboardTasks([
      ev(status: 'draft', starts: now.add(const Duration(days: 9))),
      ev(starts: now.add(const Duration(days: 9)), pending: 3),
    ], now);
    expect(tasks.first.kind, TaskKind.payments);
    expect(tasks.first.title, '3 payments to check');
    expect(tasks.last.kind, TaskKind.draft);
    expect(tasks.last.title, 'Next: add ticket types');
  });

  test('EventStats reads paper and online numbers', () {
    final s = EventStats.fromJson({
      'capacity': 200,
      'total_tickets': 150,
      'online_tickets': 120,
      'printed_sold': 18,
      'collected_paisa': 12690000,
      'printed_cash_paisa': 2160000,
      'by_type': [
        {'ticket_type_id': 't', 'name': 'Early', 'price_paisa': 50000, 'quantity': 80, 'sold': 80, 'held': 2},
      ],
    });
    expect(s.sold, 138);
    expect(s.moneyPaisa, 14850000);
    expect(s.byType.single.held, 2);
    expect(EventStats.fromJson(null).sold, 0);
  });

  test('PayOrder takes the newest proof and the team from a list', () {
    final o = PayOrder.fromRow({
      'id': 'o1',
      'ref_code': 'TL-048213',
      'status': 'under_review',
      'total_paisa': 240000,
      'ticket_count': 2,
      'buyer_name': 'Zainab',
      'buyer_phone': '+923001234567',
      'created_at': '2026-12-08T10:00:00Z',
      'team_registrations': [
        {
          'team_name': 'Kiran',
          'member_count': 3,
          'event_sessions': {'name': 'Hackathon'},
        },
      ],
      'order_items': [
        {
          'quantity': 2,
          'ticket_types': {'name': 'Early Bird'},
        },
      ],
      'payment_proofs': [
        {'id': 'p-old', 'status': 'rejected', 'created_at': '2026-12-08T10:01:00Z'},
        {
          'id': 'p-new',
          'status': 'pending',
          'created_at': '2026-12-08T10:05:00Z',
          'transaction_id': '884210931',
          'screenshot_path': 'x.jpg',
          'is_possible_duplicate': true,
          'duplicate_order_ids': ['o2'],
          'duplicate_reasons': ['transaction_id', 'screenshot_hash'],
          'payment_accounts': {'kind': 'bank', 'bank_name': 'Meezan', 'account_number': '01230214'},
        },
      ],
    });
    expect(o.proof!.id, 'p-new');
    expect(o.isDuplicate, isTrue);
    expect(o.proof!.accountLabel, 'Meezan');
    expect(o.proof!.duplicateWhy, 'the same transaction ID and the same screenshot');
    expect(o.teamName, 'Kiran');
    expect(o.teamSession, 'Hackathon');
    expect(o.itemsLabel, '2x Early Bird');
  });

  test('form answers skip built-in fields and read yes/no', () {
    final a = formAnswers(
      [
        {'id': 'name', 'type': 'short_text', 'label': 'Full name', 'builtin': true},
        {'id': 'f1', 'type': 'yes_no', 'label': 'Laptop?'},
        {'id': 'f2', 'type': 'multi', 'label': 'Days'},
        {'id': 'f3', 'type': 'short_text', 'label': 'Empty'},
      ],
      {
        'event': {
          'name': 'Ali',
          'f1': 'yes',
          'f2': ['Fri', 'Sat'],
        },
      },
    );
    expect(a, [('Laptop?', 'Yes'), ('Days', 'Fri, Sat')]);
    expect(formAnswers(null, null), isEmpty);
    // a session form keeps its fields under member
    expect(
      formAnswers(
        {
          'member': [
            {'id': 'f1', 'type': 'short_text', 'label': 'Team role'},
          ],
        },
        {
          'event': {'f1': 'Lead'},
        },
      ),
      [('Team role', 'Lead')],
    );
  });

  test('attendee search and paper serials', () {
    expect(serialLabel('QWL', 42), 'QWL-0042');
    expect(serialLabel('QWL', 12345), 'QWL-12345');
    final a = OrgAttendee(
      id: 't',
      code: 'TKL-8821',
      name: 'Zainab Tariq',
      type: 'Early',
      requiresCard: false,
      status: 'valid',
      source: 'online',
      createdAt: now,
      phone: '+92 300 4128910',
      orderRef: 'TL-048213',
    );
    expect(a.matches('zainab'), isTrue);
    expect(a.matches('8821'), isTrue);
    expect(a.matches('4128910'), isTrue);
    expect(a.matches('048213'), isTrue);
    expect(a.matches('hamza'), isFalse);
  });

  test('waited', () {
    expect(waited(now.subtract(const Duration(minutes: 14)), now), '14m');
    expect(waited(now.subtract(const Duration(hours: 3)), now), '3h');
    expect(waited(now.subtract(const Duration(days: 2)), now), '2d');
  });

  group('form builder (D-068, D-069, D-099)', () {
    const yes = FormFieldDef(id: 'f_a', type: 'yes_no', label: 'Built an MVP?', required: true, hidden: false);
    const deck = FormFieldDef(
      id: 'f_b',
      type: 'file',
      label: 'Pitch deck',
      required: true,
      hidden: false,
      showIfField: 'f_a',
      showIfEquals: 'yes',
    );

    test('moving a field above its condition drops the condition', () {
      final moved = moveField([yes, deck], 1, -1);
      expect(moved.map((f) => f.id), ['f_b', 'f_a']);
      expect(moved.first.showIfField, isNull);
      expect(moveField([yes, deck], 0, -1), [yes, deck]);
    });

    test('removing a field clears conditions that waited for it', () {
      final left = removeField([yes, deck], 'f_a');
      expect(left.single.id, 'f_b');
      expect(left.single.showIfField, isNull);
    });

    test('copying a form gives its own questions fresh ids and keeps conditions', () {
      final copy = copyForm(const EditableForm(member: [...defaultMemberFields], team: [yes, deck]));
      expect(copy.member.map((f) => f.id), defaultMemberFields.map((f) => f.id).toList()..[5] = copy.member[5].id);
      expect(copy.member[5].id, isNot('department'));
      expect(copy.team[0].id, isNot('f_a'));
      expect(copy.team[1].showIfField, copy.team[0].id);
    });

    test('templates and checks', () {
      final named = ticketTemplates.firstWhere((t) => t.$1 == 'named').$3();
      expect(levelOf(named.firstWhere((f) => f.id == 'name')), 'required');
      for (final t in formTemplates) {
        expect(checkForm(t.$3(), ticket: false), isNull, reason: t.$1);
      }
      expect(checkForm(const EditableForm(member: [deck, yes]), ticket: true), contains('earlier choice'));
      expect(checkForm(const EditableForm(member: [yes]), ticket: false), 'Full name is always asked.');
      expect(conditionAnswers(yes), ['yes', 'no']);
    });

    test('copyWith clears and keeps min, max and show_if; toJson sends them', () {
      final f = deck.copyWith(min: 1, max: 9);
      expect(f.showIfField, 'f_a');
      expect(f.copyWith(clearMax: true).max, isNull);
      expect(f.toJson()['show_if'], {'field': 'f_a', 'equals': 'yes'});
      expect(f.copyWith(clearShowIf: true).toJson().containsKey('show_if'), isFalse);
    });
  });

  test('team size rules (parseTeamSize)', () {
    expect(teamSizeErrors(team: false, min: '', max: ''), isEmpty);
    expect(teamSizeErrors(team: true, min: '2', max: '4'), isEmpty);
    expect(teamSizeErrors(team: true, min: '5', max: '4'), {'team_max': 'Must be at least the minimum'});
    expect(teamSizeErrors(team: true, min: '0', max: '1').keys, containsAll(['team_min', 'team_max']));
    expect(stylesForKind('concert'), nightStyles);
    expect(stylesForKind('talk'), isEmpty);
  });

  test('ticket groups and session ticket names (D-087)', () {
    EditorTicket t({bool all = false, List<String> ids = const [], String? reg}) => EditorTicket(
      id: 'x',
      name: 'T',
      pricePaisa: 0,
      quantity: 1,
      requiresCard: false,
      allSessions: all,
      sessionIds: ids,
      booked: false,
      taken: 0,
      registrationFor: reg,
    );
    expect(ticketGroupOf(t(all: true)), 'pass');
    expect(ticketGroupOf(t(ids: ['s'])), 'session');
    expect(ticketGroupOf(t()), 'entry');
    expect(ticketGroupOf(t(all: true, reg: 'Pitch')), 'team');
    expect(defaultSessionTicketName('Sufi Night'), 'Sufi Night ticket');
    expect(defaultSessionTicketName('VIP Ticket'), 'VIP Ticket');
    expect(defaultSessionTicketName('  '), '');
  });
}
