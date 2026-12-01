import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/utils/formatters.dart';

void main() {
  group('formatPkr (same as web/lib/format.ts)', () {
    test('whole rupees', () => expect(formatPkr(150000), 'Rs 1,500'));
    test('paisa fraction', () => expect(formatPkr(150050), 'Rs 1,500.50'));
    test('free label', () => expect(formatPkr(0, freeLabel: 'Free'), 'Free'));
    test('zero without label', () => expect(formatPkr(0), 'Rs 0'));
  });

  group('dates are shown in Pakistan time', () {
    final utc = DateTime.utc(2026, 12, 14, 13, 0); // 6:00 PM PKT
    test('date', () => expect(formatDate(utc), 'Mon, 14 Dec 2026'));
    test('time', () => expect(formatTime(utc), '6:00 PM'));
    test('late UTC evening is the next day in PKT', () {
      expect(formatDate(DateTime.utc(2026, 12, 14, 20, 0)), 'Tue, 15 Dec 2026');
    });
    test('badge', () => expect(dateBadge(utc), ('14', 'DEC')));
  });

  group('priceFrom', () {
    test('all free', () => expect(priceFrom([0, 0]), 'Free'));
    test('free and paid', () => expect(priceFrom([0, 50000]), 'Free+'));
    test('paid', () => expect(priceFrom([80000, 50000]), 'From Rs 500'));
    test('no types', () => expect(priceFrom([]), ''));
  });
}
