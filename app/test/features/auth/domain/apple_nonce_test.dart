import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/features/auth/domain/apple_nonce.dart';

void main() {
  test('Apple gets the SHA-256 of the raw nonce (lowercase hex)', () {
    // Known test vector: SHA-256("abc")
    expect(AppleNonce.fromRaw('abc').hashed, 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
  });

  test('every login gets a new random nonce of 43 URL-safe characters', () {
    final a = AppleNonce.generate();
    final b = AppleNonce.generate();
    expect(a.raw, isNot(b.raw));
    expect(a.raw, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
    expect(a.hashed, matches(RegExp(r'^[0-9a-f]{64}$')));
  });
}
