import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';

void main() {
  group('normalizePhone (same as web/lib/phone.ts)', () {
    for (final input in ['0300 1234567', '+92 300 1234567', '923001234567', '00923001234567', '0300-123-4567']) {
      test(input, () => expect(normalizePhone(input), '+923001234567'));
    }
    test('landline and short numbers are refused', () {
      expect(normalizePhone('051 1234567'), isNull);
      expect(normalizePhone('0300 12345'), isNull);
      expect(normalizePhone('abc'), isNull);
    });
    test('formatPhone', () => expect(formatPhone('+923001234567'), '0300 1234567'));
  });

  group('normalizeCnic', () {
    test('plain digits', () => expect(normalizeCnic('3520212345671'), '35202-1234567-1'));
    test('with dashes', () => expect(normalizeCnic('35202-1234567-1'), '35202-1234567-1'));
    test('first digit 0 or wrong length', () {
      expect(normalizeCnic('0520212345671'), isNull);
      expect(normalizeCnic('352021234567'), isNull);
    });
  });

  group('validators (same as web/lib/validation/common.ts)', () {
    test('person names: letters in any script', () {
      expect(personNameProblem('Ali Khan'), isNull);
      expect(personNameProblem('علی خان'), isNull);
      expect(personNameProblem("D'Souza-Malik"), isNull);
      expect(personNameProblem('Ali123'), isNotNull);
      expect(personNameProblem('A'), isNotNull);
    });
    test('emails', () {
      expect(isEmail('ali.khan@uni.edu.pk'), isTrue);
      expect(isEmail('ali..khan@uni.pk'), isFalse);
      expect(isEmail('.ali@uni.pk'), isFalse);
      expect(isEmail('ali@uni'), isFalse);
    });
    test('links', () {
      expect(isWebLink(normalizeLink('github.com/ali')), isTrue);
      expect(isWebLink('https://user:pw@github.com'), isFalse);
      expect(isWebLink('ftp://github.com'), isFalse);
      expect(isWebLink('https://localhost'), isFalse);
    });
    test('control characters', () {
      expect(hasControlChars('ok\ttext\nline'), isFalse);
      expect(hasControlChars('bad\u0007'), isTrue);
    });
  });
}
