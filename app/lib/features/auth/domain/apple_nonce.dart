import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Sign in with Apple replay protection (D-107): a fresh random nonce per login.
/// Apple gets its SHA-256 (embedded in the signed identity token); Supabase gets
/// the raw value and checks that they match, so a stolen token cannot be reused.
class AppleNonce {
  AppleNonce._(this.raw);

  /// A new random nonce (32 bytes from a secure random source).
  factory AppleNonce.generate() {
    final rnd = Random.secure();
    return AppleNonce._(base64UrlEncode(List<int>.generate(32, (_) => rnd.nextInt(256))).replaceAll('=', ''));
  }

  /// For tests.
  factory AppleNonce.fromRaw(String raw) => AppleNonce._(raw);

  /// Sent to Supabase with the identity token.
  final String raw;

  /// Sent to Apple: lowercase hex SHA-256 of [raw].
  String get hashed => sha256.convert(utf8.encode(raw)).toString();
}
