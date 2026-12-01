import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/utils/validators.dart';

void main() {
  group('validation (same as web/lib/validation/auth.ts)', () {
    test('password needs a letter and a number', () {
      expect(validateNewPassword('abcdefgh'), isNotNull);
      expect(validateNewPassword('12345678'), isNotNull);
      expect(validateNewPassword('abcd1234'), isNull);
    });
    test('password too short', () => expect(validateNewPassword('ab12'), isNotNull));
    test('password not the email', () {
      expect(validateNewPassword('ali123@x.pk', email: 'ALI123@x.pk'), isNotNull);
    });
    test('email', () {
      expect(validateEmail('ali@uni.edu.pk'), isNull);
      expect(validateEmail('ali@'), isNotNull);
    });
  });
}
