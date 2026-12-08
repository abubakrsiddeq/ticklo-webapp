import 'package:flutter_test/flutter_test.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/router/web_links.dart';

// D-132, D-134: every link to the website opens in the app
void main() {
  final site = Uri.parse('https://ticklo.bkrtechsolutions.com');
  const host = 'https://ticklo.bkrtechsolutions.com';
  const id = '0b6f4a3e-1c2d-4e5f-8a9b-0c1d2e3f4a5b';
  WebLink? parse(String url) => parseWebLink(Uri.parse(url), site: site);

  test('event page', () {
    expect(parse('$host/e/an-nakhlah/chai-bethak'), const EventLink('an-nakhlah', 'chai-bethak'));
    expect(parse('$host/e/an-nakhlah/chai-bethak/'), const EventLink('an-nakhlah', 'chai-bethak'));
    expect(parse('$host/e/an-nakhlah/chai-bethak/extra'), const EventLink('an-nakhlah', 'chai-bethak'));
  });

  test('festival session and competition pages', () {
    expect(parse('$host/e/acm/techfest/s/hackathon'), const EventLink('acm', 'techfest', session: 'hackathon'));
    expect(parse('$host/e/acm/techfest/register/$id'), const EventLink('acm', 'techfest', session: id));
  });

  test('society pages', () {
    expect(parse('$host/s/an-nakhlah'), const SocietyLink('an-nakhlah'));
    expect(parse('$host/e/an-nakhlah'), const SocietyLink('an-nakhlah'));
    expect(parse('$host/societies'), const AppPageLink(AppRoutes.societiesTab));
    expect(parse('$host/s'), const AppPageLink(AppRoutes.societiesTab));
  });

  test('home and Explore, with or without the slash, http too', () {
    for (final url in [
      host,
      '$host/',
      'http://ticklo.bkrtechsolutions.com',
      '$host/events?q=qawwali',
      '$host/offline',
    ]) {
      expect(parse(url), const AppPageLink(AppRoutes.events), reason: url);
    }
    expect(parse('$host/some-made-up-page'), const AppPageLink(AppRoutes.events));
  });

  test("the person's own pages ask for a login", () {
    expect(parse('$host/me/tickets'), const AppPageLink(AppRoutes.tickets));
    expect(parse('$host/me/tickets/$id'), AppPageLink(AppRoutes.ticket(id), needsLogin: true));
    expect(parse('$host/me/history'), const AppPageLink(AppRoutes.myHistory, needsLogin: true));
    expect(parse('$host/me/profile'), const AppPageLink(AppRoutes.editProfile, needsLogin: true));
    expect(parse('$host/me/ambassador'), const AppPageLink(AppRoutes.myAmbassador, needsLogin: true));
    expect(parse('$host/checkout/$id'), AppPageLink(AppRoutes.order(id), needsLogin: true));
    expect(parse('$host/checkout/$id/status'), AppPageLink(AppRoutes.order(id), needsLogin: true));
    expect(parse('$host/checkout/not-an-id'), const AppPageLink(AppRoutes.tickets));
  });

  test('event day, desk, ambassador and session manager pages', () {
    expect(parse('$host/event-day'), const AppPageLink(AppRoutes.eventDay, needsLogin: true));
    expect(parse('$host/scan'), const AppPageLink(AppRoutes.eventDay, needsLogin: true));
    expect(parse('$host/scan/$id'), AppPageLink(AppRoutes.scanDoors(id), needsLogin: true));
    expect(parse('$host/sell/$id'), AppPageLink(AppRoutes.desk(id), needsLogin: true));
    expect(parse('$host/sell/$id/promote'), AppPageLink(AppRoutes.promote(id), needsLogin: true));
    expect(parse('$host/manage'), const AppPageLink(AppRoutes.mySessions, needsLogin: true));
    expect(parse('$host/manage/$id'), AppPageLink(AppRoutes.manageSession(id), needsLogin: true));
    expect(parse('$host/login'), const AppPageLink(AppRoutes.login));
    expect(parse('$host/signup'), const AppPageLink(AppRoutes.signup));
  });

  test('organizer screens in the app (D-133)', () {
    expect(parse('$host/org'), const AppPageLink(AppRoutes.organize, needsLogin: true));
    expect(parse('$host/org/new'), const AppPageLink(AppRoutes.registerSociety, needsLogin: true));
    expect(parse('$host/org/invitations'), const AppPageLink(AppRoutes.invitations, needsLogin: true));
    expect(parse('$host/org/an-nakhlah'), AppPageLink(AppRoutes.orgHome('an-nakhlah'), needsLogin: true));
    // D-135: an event's pages
    const ev = '/org/an-nakhlah/events/chai-bethak';
    expect(parse('$host$ev'), const AppPageLink(ev, needsLogin: true));
    expect(parse('$host$ev/payments?tab=approved'), const AppPageLink('$ev/payments', needsLogin: true));
    expect(parse('$host$ev/edit'), const AppPageLink('$ev/tickets', needsLogin: true));
    expect(parse('$host$ev/guide'), const AppPageLink(ev, needsLogin: true));
    expect(parse('$host$ev/print/b1'), const AppPageLink('$ev/print/b1', needsLogin: true));
    expect(parse('$host/org/an-nakhlah/events/new'), const AppPageLink('/org/an-nakhlah/events/new', needsLogin: true));
    // D-138: the society pages
    for (final page in ['team', 'payment-accounts', 'settings', 'history']) {
      expect(parse('$host/org/an-nakhlah/$page'), AppPageLink('/org/an-nakhlah/$page', needsLogin: true));
    }
    expect(AppRoutes.fromWebPath('/org/an-nakhlah/payment-accounts'), '/org/an-nakhlah/payment-accounts');
    // D-143: nothing under /org opens the website any more
    expect(parse('$host/org/an-nakhlah/billing'), AppPageLink(AppRoutes.orgHome('an-nakhlah'), needsLogin: true));
    expect(parse('$host/org/an-nakhlah/events'), AppPageLink(AppRoutes.orgHome('an-nakhlah'), needsLogin: true));
    expect(parse('$host$ev/print/new'), const AppPageLink('$ev/print/new', needsLogin: true));
    expect(parse('$host$ev/print/b1/design'), const AppPageLink('$ev/print/b1', needsLogin: true));
    expect(parse('$host$ev/schedule?add=competition'), const AppPageLink('$ev/schedule', needsLogin: true));
    expect(parse('$host/org/new/'), const AppPageLink(AppRoutes.registerSociety, needsLogin: true));
  });

  test('team invite links open the invite screen (D-143)', () {
    final token = 'a1b2c3d4' * 8;
    expect(parse('$host/invite/$token'), AppPageLink(AppRoutes.invite(token), needsLogin: true));
    expect(parse('$host/invite'), const AppPageLink(AppRoutes.invitations, needsLogin: true));
    expect(parse('$host/invite/%3Cx%3E'), const AppPageLink(AppRoutes.events));
  });

  test('admin pages open the admin screens (D-141), keeping only their query words', () {
    expect(parse('$host/admin'), const AppPageLink('/admin', needsLogin: true));
    expect(parse('$host/admin/approvals'), const AppPageLink('/admin/approvals', needsLogin: true));
    const id = '0b6f3b4e-8c1d-4b5a-9a51-2f0f6f4b6c11';
    expect(parse('$host/admin/orders/$id'), const AppPageLink('/admin/orders/$id', needsLogin: true));
    expect(
      parse('$host/admin/logs?tab=emails&failed=1&utm=x'),
      const AppPageLink('/admin/logs?tab=emails', needsLogin: true),
    );
    expect(parse('$host/admin/users?q=ali'), const AppPageLink('/admin/users?q=ali', needsLogin: true));
  });

  test('pages without an app screen open in the built-in browser, always https', () {
    for (final path in ['/privacy', '/terms', '/about', '/contact', '/account-deletion']) {
      expect(parse('$host$path'), WebPageLink(Uri.parse('$host$path')), reason: path);
    }
    expect(parse('http://ticklo.bkrtechsolutions.com/privacy'), WebPageLink(Uri.parse('$host/privacy')));
    // never claimed, but if one arrives it is finished in the browser, not in the app
    expect(parse('$host/auth/confirm?token_hash=x'), WebPageLink(Uri.parse('$host/auth/confirm?token_hash=x')));
  });

  test('ambassador code is cleaned and checked', () {
    expect(parse('$host/e/a/b?ref=ali-10'), const EventLink('a', 'b', ref: 'ALI10'));
    expect(parse('$host/e/a/b?ref=x'), const EventLink('a', 'b'));
    expect(parse('$host/e/a/b?ref=${'A' * 17}'), const EventLink('a', 'b'));
  });

  test('other sites and login callbacks are not ours', () {
    for (final url in [
      'https://evil.example.com/e/a/b',
      'https://ticklo.bkrtechsolutions.com.evil.com/e/a/b',
      'https://ticklo.bkrtechsolutions.com:8443/e/a/b',
      'ftp://ticklo.bkrtechsolutions.com/e/a/b',
      'com.bkrtechsolutions.ticklo://login-callback?code=x',
    ]) {
      expect(parse(url), isNull, reason: url);
    }
  });

  test('odd characters never reach an app path', () {
    expect(parse('$host/e/a/%3Cscript%3E'), const AppPageLink(AppRoutes.events));
    expect(parse('$host/me/tickets/..%2F..'), const AppPageLink(AppRoutes.events));
  });

  test('normalizeRefCode matches the website', () {
    expect(normalizeRefCode(' ali-10 '), 'ALI10');
    expect(normalizeRefCode('--'), isNull);
    expect(isValidRefCode('AB'), isFalse);
    expect(isValidRefCode('ALI10'), isTrue);
  });
}
