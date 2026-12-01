import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/events/data/events_repository.dart';

void main() {
  group('cleanSearch', () {
    test('removes PostgREST filter characters', () => expect(cleanSearch('music,(night)*'), 'music night'));
    test('keeps Urdu letters', () => expect(cleanSearch('مشاعرہ 2026'), 'مشاعرہ 2026'));
    test('max 60 characters', () => expect(cleanSearch('a' * 100).length, 60));
  });
}
