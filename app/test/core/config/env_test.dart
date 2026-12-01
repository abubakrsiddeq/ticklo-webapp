import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:ticklo/core/config/env.dart';

/// A fake legacy Supabase key (JWT) with the given role. Not a real key.
String fakeJwt(String role) {
  String part(Map<String, Object> m) => base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return '${part({'alg': 'HS256', 'typ': 'JWT'})}.${part({'iss': 'supabase', 'role': role})}.signature';
}

String? check({
  String url = 'https://abc.supabase.co',
  String? key,
  String site = 'https://ticklo.pk',
  bool debug = false,
}) => checkSettings(supabaseUrl: url, supabaseKey: key ?? fakeJwt('anon'), siteUrl: site, allowLocalHttp: debug);

void main() {
  group('checkSettings refuses unsafe app settings', () {
    test('anon JWT key and https addresses are fine', () => expect(check(), isNull));
    test('publishable key is fine', () => expect(check(key: 'sb_publishable_abc123'), isNull));
    test('missing values', () => expect(check(url: ''), isNotNull));

    test('service role JWT is refused', () {
      expect(check(key: fakeJwt('service_role')), contains('secret'));
    });
    test('new style secret key is refused', () {
      expect(check(key: 'sb_secret_abc123'), contains('secret'));
    });

    test('plain http Supabase URL is refused', () {
      expect(check(url: 'http://abc.supabase.co'), contains('https'));
    });
    test('plain http site URL is refused', () {
      expect(check(site: 'http://ticklo.pk'), contains('https'));
    });
    test('local http is allowed only in debug builds', () {
      expect(check(url: 'http://10.0.2.2:54321', debug: true), isNull);
      expect(check(url: 'http://localhost:54321', debug: true), isNull);
      expect(check(url: 'http://10.0.2.2:54321'), isNotNull);
    });
    test('http to a real host is refused even in debug', () {
      expect(check(url: 'http://abc.supabase.co', debug: true), isNotNull);
    });
    test('garbage URL is refused', () => expect(check(url: 'not a url'), isNotNull));
  });
}
