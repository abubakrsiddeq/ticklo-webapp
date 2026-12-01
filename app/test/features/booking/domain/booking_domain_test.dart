import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/booking/domain/booking_cart.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/booking_ticket_type.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/domain/code_preview.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';

final now = DateTime.utc(2026, 12, 10, 12);

FormFieldDef field(
  String id,
  String type, {
  bool required = false,
  bool hidden = false,
  bool builtin = false,
  List<String> options = const [],
  num? min,
  num? max,
  String? showIfField,
  String? showIfEquals,
}) => FormFieldDef(
  id: id,
  type: type,
  label: id,
  required: required,
  hidden: hidden,
  builtin: builtin,
  options: options,
  min: min,
  max: max,
  showIfField: showIfField,
  showIfEquals: showIfEquals,
);

BookingTicketType type(
  String id, {
  int price = 50000,
  int remaining = 100,
  int? early,
  DateTime? earlyUntil,
  DateTime? saleStarts,
  DateTime? saleEnds,
  bool card = false,
}) => BookingTicketType(
  id: id,
  name: 'Type $id',
  description: null,
  pricePaisa: price,
  earlyPricePaisa: early,
  earlyUntil: earlyUntil,
  remaining: remaining,
  requiresStudentCard: card,
  saleStartsAt: saleStarts,
  saleEndsAt: saleEnds,
);

BookingEvent event({
  List<BookingTicketType>? types,
  List<FormFieldDef> fields = const [],
  int maxPerOrder = 5,
  String status = 'published',
  bool paused = false,
  bool sessions = false,
  int startsInDays = 3,
}) => BookingEvent(
  id: 'e1',
  name: 'Qawwali Night',
  webPath: '/e/music/qawwali',
  societyName: 'Music Society',
  startsAt: now.add(Duration(days: startsInDays)),
  endsAt: now.add(Duration(days: startsInDays, hours: 4)),
  status: status,
  maxPerOrder: maxPerOrder,
  paused: paused,
  hasSessions: sessions,
  fields: fields,
  ticketTypes: types ?? [type('a'), type('b')],
);

void main() {
  group('checkAnswers (same as web checkAnswers)', () {
    test('required, select, yes/no, multi, number range', () {
      final fields = [
        field('level', 'select', required: true, options: ['Beginner', 'Advanced']),
        field('laptop', 'yes_no', required: true),
        field('langs', 'multi', options: ['Dart', 'Go']),
        field('age', 'number', min: 16, max: 30),
      ];
      final e = checkAnswers(fields, {
        'level': 'Expert',
        'langs': ['Rust'],
        'age': '40',
      });
      expect(e['level'], 'Choose from the list');
      expect(e['laptop'], 'Required');
      expect(e['langs'], 'Choose from the list');
      expect(e['age'], 'Between 16 and 30');
      expect(
        checkAnswers(fields, {
          'level': 'Advanced',
          'laptop': 'yes',
          'langs': ['Dart'],
          'age': '20',
        }),
        isEmpty,
      );
    });
    test('show_if: a hidden follow-up question is not checked', () {
      final fields = [
        field('mun', 'yes_no', required: true),
        field('count', 'number', required: true, showIfField: 'mun', showIfEquals: 'yes'),
      ];
      expect(checkAnswers(fields, {'mun': 'no'}), isEmpty);
      expect(checkAnswers(fields, {'mun': 'yes'})['count'], 'Required');
    });
    test('phone, CNIC, email, link, date', () {
      final fields = [
        field('p', 'phone'),
        field('c', 'cnic'),
        field('m', 'email'),
        field('u', 'url'),
        field('d', 'date'),
      ];
      final e = checkAnswers(fields, {'p': '12345', 'c': '123', 'm': 'x@', 'u': 'not a link', 'd': '2026-02-31'});
      expect(e.keys, containsAll(['p', 'c', 'm', 'u', 'd']));
      expect(
        checkAnswers(fields, {
          'p': '0300 1234567',
          'c': '3520212345671',
          'm': 'ali@gmail.com',
          'u': 'github.com/ali',
          'd': '2004-05-17',
        }),
        isEmpty,
      );
    });
    test('built-in name and roll number rules', () {
      final fields = [field('name', 'short_text', builtin: true), field('roll_no', 'short_text', builtin: true)];
      final e = checkAnswers(fields, {'name': 'Ali 2', 'roll_no': '#12'});
      expect(e['name'], isNotNull);
      expect(e['roll_no'], 'Letters, numbers, - / . only');
    });
  });

  test('answersPayload cleans values like the web (phone +92, CNIC dashes, email lower, link https)', () {
    final fields = [
      field('phone', 'phone', builtin: true),
      field('c', 'cnic'),
      field('m', 'email'),
      field('u', 'url'),
      field('skip', 'short_text'),
    ];
    expect(
      answersPayload(fields, {
        'phone': '0300 1234567',
        'c': '3520212345671',
        'm': 'Ali@Gmail.com',
        'u': 'github.com/ali',
        'skip': '  ',
      }),
      {'phone': '+923001234567', 'c': '35202-1234567-1', 'm': 'ali@gmail.com', 'u': 'https://github.com/ali'},
    );
  });

  group('ticketFieldsOf', () {
    test('older settings become built-in fields', () {
      final f = ticketFieldsOf(null, names: 'required', university: 'optional');
      expect(builtinFieldsOf(f).map((x) => (x.id, x.required)), [('name', true), ('university', false)]);
    });
    test('the event form wins and keeps the website order of built-ins', () {
      final f = ticketFieldsOf([
        {'id': 'university', 'type': 'short_text', 'label': 'Uni', 'required': true, 'builtin': true},
        {'id': 'name', 'type': 'short_text', 'label': 'Name', 'required': true, 'builtin': true},
        {'id': 'f_1', 'type': 'yes_no', 'label': 'Laptop?', 'required': true},
        {'id': 'f_2', 'type': 'short_text', 'label': 'Old', 'hidden': true},
      ]);
      expect(builtinFieldsOf(f).map((x) => x.id), ['name', 'university']);
      expect(customFieldsOf(f).map((x) => x.id), ['f_1']);
    });
  });

  group('BookingTicketType', () {
    test('early bird price until its date', () {
      final t = type('a', price: 100000, early: 80000, earlyUntil: now.add(const Duration(days: 1)));
      expect(t.priceNow(now), 80000);
      expect(t.priceNow(now.add(const Duration(days: 2))), 100000);
    });
    test('sale window: own dates, else until the event starts', () {
      final start = now.add(const Duration(days: 3));
      expect(
        type('a', saleStarts: now.add(const Duration(hours: 1))).saleState(now, eventStartsAt: start),
        SaleState.notStarted,
      );
      expect(
        type('a', saleEnds: now.subtract(const Duration(hours: 1))).saleState(now, eventStartsAt: start),
        SaleState.ended,
      );
      expect(type('a').saleState(now, eventStartsAt: start), SaleState.on);
      expect(type('a').saleState(start, eventStartsAt: start), SaleState.ended);
      expect(type('a', remaining: 0).canBuy(now, eventStartsAt: start), isFalse);
    });
  });

  group('BookingEvent', () {
    test('festivals and file uploads are booked on the website', () {
      expect(event(sessions: true).webOnlyReason, WebOnlyReason.festival);
      expect(event(fields: [field('cv', 'file')]).webOnlyReason, WebOnlyReason.fileUpload);
      expect(event(fields: [field('cv', 'file', hidden: true)]).webOnlyReason, isNull);
    });
    test('on sale and the closed reasons', () {
      expect(event().onSale(now), isTrue);
      expect(event(paused: true).closedReason(now), contains('paused'));
      expect(event(status: 'cancelled').closedReason(now), contains('cancelled'));
      expect(event(types: [type('a', remaining: 0)]).closedReason(now), 'Sold out.');
      expect(event(status: 'pending_review').onSale(now), isFalse);
    });
  });

  group('BookingCart', () {
    test('quantity stays within what is left and the per-order limit', () {
      final e = event(types: [type('a', remaining: 2), type('b')], maxPerOrder: 3);
      var c = BookingCart(event: e);
      for (var i = 0; i < 5; i++) {
        c = c.change(e.ticketTypes[0], 1);
      }
      expect(c.quantityOf('a'), 2, reason: 'only 2 left');
      for (var i = 0; i < 5; i++) {
        c = c.change(e.ticketTypes[1], 1);
      }
      expect(c.quantityOf('b'), 1, reason: 'max 3 per order');
      expect(c.totalQuantity, 3);
      c = c.change(e.ticketTypes[0], -5);
      expect(c.quantityOf('a'), 0);
    });
    test('total uses the price in force', () {
      final e = event(types: [type('a', price: 100000, early: 60000, earlyUntil: now.add(const Duration(days: 1)))]);
      expect(BookingCart(event: e).change(e.ticketTypes[0], 2).totalPaisa(now), 120000);
    });
    test('no form: no attendees sent', () {
      final e = event();
      final c = BookingCart(event: e).change(e.ticketTypes[0], 1);
      expect(c.asksDetails, isFalse);
      expect(c.attendees, isNull);
      expect(c.items, [
        {'ticket_type_id': 'a', 'quantity': 1},
      ]);
    });
    test('form: one entry per ticket, built-ins on the ticket, own questions under "event"', () {
      final e = event(
        fields: [field('name', 'short_text', required: true, builtin: true), field('laptop', 'yes_no', required: true)],
      );
      var c = BookingCart(event: e).change(e.ticketTypes[0], 2);
      expect(c.slots.map((s) => s.key), ['a:0', 'a:1']);
      expect(c.validate().keys, containsAll(['a:0:name', 'a:0:laptop', 'a:1:name', 'a:1:laptop']));
      c = c.setAnswer('a:0', 'name', 'Ali Khan').setAnswer('a:0', 'laptop', 'yes');
      c = c.setAnswer('a:1', 'name', 'Sara Ahmed').setAnswer('a:1', 'laptop', 'no');
      expect(c.validate(), isEmpty);
      expect(c.attendees, [
        {
          'ticket_type_id': 'a',
          'name': 'Ali Khan',
          'answers': {
            'event': {'laptop': 'yes'},
          },
        },
        {
          'ticket_type_id': 'a',
          'name': 'Sara Ahmed',
          'answers': {
            'event': {'laptop': 'no'},
          },
        },
      ]);
    });
    test('student card note when a picked type needs it', () {
      final e = event(types: [type('a'), type('b', card: true)]);
      final c = BookingCart(event: e).change(e.ticketTypes[0], 1);
      expect(c.needsStudentCard, isFalse);
      expect(c.change(e.ticketTypes[1], 1).needsStudentCard, isTrue);
    });
  });

  group('CheckoutOrder (same rules as the web checkout)', () {
    CheckoutOrder order({
      String status = 'awaiting_payment',
      int holdMinutes = 30,
      int proofs = 0,
      String eventStatus = 'published',
      DateTime? saleEnds,
    }) => CheckoutOrder(
      id: 'o1',
      refCode: 'TL-048213',
      status: status,
      totalPaisa: 150000,
      discountPaisa: 0,
      ticketCount: 2,
      holdExpiresAt: now.add(Duration(minutes: holdMinutes)),
      requiresStudentCard: false,
      rejectReason: null,
      eventId: 'e1',
      eventName: 'Qawwali Night',
      eventStatus: eventStatus,
      eventStartsAt: now.add(const Duration(days: 2)),
      eventEndsAt: now.add(const Duration(days: 2, hours: 4)),
      societyName: 'Music Society',
      eventWebPath: '/e/music/qawwali',
      lines: [OrderLine(ticketTypeName: 'General', quantity: 2, saleEndsAt: saleEnds)],
      accounts: const [],
      proofCount: proofs,
      lastProof: null,
    );

    test('hold ran out: expired, no upload, no cancel', () {
      final o = order(holdMinutes: -1);
      expect(o.effectiveStatus(now), 'expired');
      expect(o.canUpload(now), isFalse);
      expect(o.canCancel(now), isFalse);
    });
    test('waiting for payment: upload and cancel (until a screenshot was sent)', () {
      expect(order().canUpload(now), isTrue);
      expect(order().canCancel(now), isTrue);
      expect(order(proofs: 1).canCancel(now), isFalse);
    });
    test('rejected: new upload only while the sale is open', () {
      expect(order(status: 'rejected').canUpload(now), isTrue);
      expect(order(status: 'rejected', saleEnds: now.subtract(const Duration(hours: 1))).canUpload(now), isFalse);
      expect(order(status: 'rejected', eventStatus: 'cancelled').canRetry(now), isFalse);
    });
    test('summary', () => expect(order().itemsSummary, '2× General'));
  });

  test('CodePreview labels', () {
    expect(
      CodePreview.fromJson({'kind': 'promo', 'code': 'EARLY10', 'discountType': 'percent', 'discountValue': 10}).label,
      'Promo code EARLY10 added: 10% off',
    );
    expect(
      CodePreview.fromJson({
        'kind': 'ambassador',
        'code': 'ALI',
        'name': 'Ali',
        'discountType': 'fixed',
        'discountValue': 5000,
        'minTickets': 2,
      }).label,
      'Code ALI (Ali) added: Rs 50 off each ticket (with 2 or more tickets)',
    );
  });
}
