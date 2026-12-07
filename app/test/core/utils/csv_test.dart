import 'package:flutter_test/flutter_test.dart';
import 'package:ticklo/core/utils/csv.dart';

void main() {
  test('quotes commas and quotes, guards formulas, adds a BOM', () {
    final csv = toCsv(['Name', 'Note'], [
      ['Ali, Khan', 'said "hi"'],
      ['=SUM(A1)', null],
    ]);
    expect(csv.startsWith('﻿'), isTrue);
    expect(csv, contains('"Ali, Khan","said ""hi"""'));
    expect(csv, contains("'=SUM(A1),"));
    expect(csv.endsWith('\r\n'), isTrue);
  });
}
