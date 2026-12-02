import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/booking/domain/booking_cart.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_session.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

final now = DateTime.utc(2026, 12, 10, 12);

FormFieldDef f(String id, String type, {bool required = false, bool hidden = false, bool builtin = false}) =>
    FormFieldDef(id: id, type: type, label: id, required: required, hidden: hidden, builtin: builtin);

BookingSession session(
  String id, {
  int hour = 14,
  bool pass = true,
  List<FormFieldDef> fields = const [],
  String kind = 'workshop',
}) => BookingSession(
  id: id,
  name: 'Session $id',
  kind: kind,
  startsAt: now.add(Duration(days: 2, hours: hour - 12)),
  endsAt: now.add(Duration(days: 2, hours: hour - 10)),
  passAccess: pass,
  fields: fields,
);

BookingTicketType type(String id, {bool all = false, List<String> sessions = const []}) => BookingTicketType(
  id: id,
  name: 'Type $id',
  description: null,
  pricePaisa: 50000,
  earlyPricePaisa: null,
  earlyUntil: null,
  remaining: 50,
  requiresStudentCard: false,
  saleStartsAt: null,
  saleEndsAt: null,
  allSessions: all,
  sessionIds: sessions,
);

BookingEvent festival(List<BookingTicketType> types, List<BookingSession> sessions) => BookingEvent(
  id: 'e1',
  name: 'Aurex 2.0',
  webPath: '/e/s/aurex',
  societyName: 'SPADES',
  startsAt: now.add(const Duration(days: 1)),
  endsAt: now.add(const Duration(days: 4)),
  status: 'published',
  maxPerOrder: 10,
  paused: false,
  hasSessions: true,
  fields: const [],
  ticketTypes: types,
  sessions: sessions,
);

void main() {
  test('mergeBuiltins keeps the strictest version of each detail', () {
    final merged = mergeBuiltins([
      [f('name', 'short_text', builtin: true), f('university', 'short_text', builtin: true, hidden: true)],
      [f('name', 'short_text', builtin: true, required: true), f('university', 'short_text', builtin: true)],
    ]);
    expect(merged.map((x) => x.id), ['name', 'university']);
    expect(merged.first.required, isTrue);
  });

  test('a session ticket asks its session questions, a pass only built-ins', () {
    final ws = session(
      'ws',
      fields: [f('name', 'short_text', builtin: true, required: true), f('laptop', 'yes_no', required: true)],
    );
    final night = session('night', hour: 20, fields: [f('name', 'short_text', builtin: true)]);
    final e = festival(
      [
        type('pass', all: true),
        type('wst', sessions: ['ws']),
      ],
      [ws, night],
    );
    final cart = BookingCart(event: e).change(e.ticketTypes[0], 1).change(e.ticketTypes[1], 1);
    expect(cart.formsFor(e.ticketTypes[0]), isEmpty);
    expect(cart.builtinsFor(e.ticketTypes[0]).single.required, isTrue, reason: 'strictest across pass sessions');
    expect(cart.formsFor(e.ticketTypes[1]).single.key, 'ws');
    final errs = cart.validate();
    expect(errs.keys, containsAll(['pass:0:name', 'wst:0:name', 'wst:0:ws:laptop']));

    final filled = cart
        .setAnswer('pass:0', 'name', 'Ali Khan')
        .setAnswer('wst:0', 'name', 'Sara Ahmed')
        .setFormAnswer('wst:0', 'ws', 'laptop', 'yes');
    expect(filled.validate(), isEmpty);
    expect(filled.attendees, [
      {'ticket_type_id': 'pass', 'name': 'Ali Khan', 'answers': <String, Object>{}},
      {
        'ticket_type_id': 'wst',
        'name': 'Sara Ahmed',
        'answers': {
          'ws': {'laptop': 'yes'},
        },
      },
    ]);
  });

  test('competitions are never opened by tickets', () {
    final comp = session('comp', kind: 'competition', pass: false);
    final e = festival([type('pass', all: true)], [comp]);
    expect(e.sessionsOf(e.ticketTypes.single), isEmpty);
  });

  test('clashes between sessions picked by name, not passes', () {
    final a = session('a', hour: 14);
    final b = session('b', hour: 15);
    final c = session('c', hour: 18);
    final e = festival(
      [
        type('ta', sessions: ['a']),
        type('tb', sessions: ['b']),
        type('tc', sessions: ['c']),
      ],
      [a, b, c],
    );
    final cart = BookingCart(
      event: e,
    ).change(e.ticketTypes[0], 1).change(e.ticketTypes[1], 1).change(e.ticketTypes[2], 1);
    expect(cart.clashes.map((x) => '${x.$1.id}-${x.$2.id}'), ['a-b']);
  });

  test('festival tickets sell until their last session starts', () {
    final late = session('late', hour: 20);
    final e = festival(
      [
        type('t', sessions: ['late']),
      ],
      [late],
    );
    expect(e.saleEndFor(e.ticketTypes.single), late.startsAt);
    expect(e.canBuy(e.ticketTypes.single, now.add(const Duration(days: 1, hours: 2))), isTrue);
  });
}
