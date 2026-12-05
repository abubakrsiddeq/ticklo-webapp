import 'package:flutter_test/flutter_test.dart';
import 'package:ticklo/core/router/web_links.dart';

// D-132: website links the app opens
void main() {
  final site = Uri.parse('https://ticklo.bkrtechsolutions.com');
  WebLink? parse(String url) => parseWebLink(Uri.parse(url), site: site);

  test('event page', () {
    expect(
      parse('https://ticklo.bkrtechsolutions.com/e/an-nakhlah/chai-bethak'),
      const EventLink('an-nakhlah', 'chai-bethak'),
    );
    expect(
      parse('https://ticklo.bkrtechsolutions.com/e/an-nakhlah/chai-bethak/'),
      const EventLink('an-nakhlah', 'chai-bethak'),
    );
  });

  test('festival session and competition pages', () {
    expect(
      parse('https://ticklo.bkrtechsolutions.com/e/acm/techfest/s/hackathon'),
      const EventLink('acm', 'techfest', session: 'hackathon'),
    );
    expect(
      parse('https://ticklo.bkrtechsolutions.com/e/acm/techfest/register/0b6f4a3e-1c2d-4e5f-8a9b-0c1d2e3f4a5b'),
      const EventLink('acm', 'techfest', session: '0b6f4a3e-1c2d-4e5f-8a9b-0c1d2e3f4a5b'),
    );
  });

  test('society page', () {
    expect(parse('https://ticklo.bkrtechsolutions.com/s/an-nakhlah'), const SocietyLink('an-nakhlah'));
  });

  test('ambassador code is cleaned and checked', () {
    expect(parse('https://ticklo.bkrtechsolutions.com/e/a/b?ref=ali-10'), const EventLink('a', 'b', ref: 'ALI10'));
    expect(parse('https://ticklo.bkrtechsolutions.com/e/a/b?ref=x'), const EventLink('a', 'b'));
    expect(parse('https://ticklo.bkrtechsolutions.com/e/a/b?ref=${'A' * 17}'), const EventLink('a', 'b'));
  });

  test('other sites, login links and website-only pages are ignored', () {
    for (final url in [
      'https://evil.example.com/e/a/b',
      'https://ticklo.bkrtechsolutions.com.evil.com/e/a/b',
      'http://ticklo.bkrtechsolutions.com/e/a/b',
      'com.bkrtechsolutions.ticklo://login-callback?code=x',
      'https://ticklo.bkrtechsolutions.com/checkout/123',
      'https://ticklo.bkrtechsolutions.com/auth/callback',
      'https://ticklo.bkrtechsolutions.com/org/an-nakhlah',
      'https://ticklo.bkrtechsolutions.com/e/only-society',
      'https://ticklo.bkrtechsolutions.com/s/a/b',
      'https://ticklo.bkrtechsolutions.com/e/a/%3Cscript%3E',
    ]) {
      expect(parse(url), isNull, reason: url);
    }
  });

  test('normalizeRefCode matches the website', () {
    expect(normalizeRefCode(' ali-10 '), 'ALI10');
    expect(normalizeRefCode('--'), isNull);
    expect(isValidRefCode('AB'), isFalse);
    expect(isValidRefCode('ALI10'), isTrue);
  });
}
