import 'package:flutter/foundation.dart';

import 'package:ticklo/core/router/app_routes.dart';

/// D-132, D-134: a link to the TickLO website that the app opens itself (Android
/// App Links, iOS Universal Links). Every page of the site: the ones the app has a
/// screen for open that screen, the others (deeper organizer dashboard pages,
/// legal pages, invites) open in the app's built-in browser. Keep in step with
/// web/lib/app-links.ts and the intent filter in AndroidManifest.xml.
///
/// A link only opens a screen. It never books, joins, accepts or pays
/// anything (SECURITY.md): the person still taps every button themselves.
@immutable
sealed class WebLink {
  const WebLink();
}

/// `/s/<society>`
final class SocietyLink extends WebLink {
  const SocietyLink(this.orgSlug);
  final String orgSlug;

  @override
  bool operator ==(Object other) => other is SocietyLink && other.orgSlug == orgSlug;
  @override
  int get hashCode => orgSlug.hashCode;
}

/// `/e/<society>/<event>`, `/e/<society>/<event>/s/<session>` (D-070) and
/// `/e/<society>/<event>/register/<session id>`, with an optional ambassador `?ref=CODE`.
final class EventLink extends WebLink {
  const EventLink(this.orgSlug, this.eventSlug, {this.session, this.ref});
  final String orgSlug;
  final String eventSlug;

  /// Session slug or id, when the link is to a festival session or competition.
  final String? session;

  /// Ambassador code from ?ref= (already normalized and valid), or null.
  final String? ref;

  @override
  bool operator ==(Object other) =>
      other is EventLink &&
      other.orgSlug == orgSlug &&
      other.eventSlug == eventSlug &&
      other.session == session &&
      other.ref == ref;
  @override
  int get hashCode => Object.hash(orgSlug, eventSlug, session, ref);
}

/// An app screen reached without looking anything up.
final class AppPageLink extends WebLink {
  const AppPageLink(this.path, {this.needsLogin = false});
  final String path;

  /// The screen is about the person's own things: log in first, then go there.
  final bool needsLogin;

  @override
  bool operator ==(Object other) => other is AppPageLink && other.path == path && other.needsLogin == needsLogin;
  @override
  int get hashCode => Object.hash(path, needsLogin);
}

/// A website page the app has no screen for, shown in the app's built-in browser.
final class WebPageLink extends WebLink {
  const WebPageLink(this.uri);
  final Uri uri;

  @override
  bool operator ==(Object other) => other is WebPageLink && other.uri == uri;
  @override
  int get hashCode => uri.hashCode;
}

final _slug = RegExp(r'^[A-Za-z0-9-]{1,100}$');
final _id = RegExp(r'^[0-9a-fA-F-]{36}$');

/// Website sections without an app screen (yet): opened in the built-in browser.
const _webOnlySections = {'about', 'contact', 'privacy', 'terms', 'account-deletion', 'invite'};

/// The query words the admin pages read (search, filters, tabs).
const _adminQuery = {'q', 'filter', 'status', 'show', 'tab', 'section'};

/// Paths that finish a login or an email link in the browser, and files. The phone
/// does not send them to the app (see WEB_ONLY_PATHS); if one arrives anyway it is
/// shown in the built-in browser, never handled by the app.
const _browserOnlySections = {
  'auth',
  'reset-password',
  'confirm-email',
  'api',
  '.well-known',
  '_next',
  'brand',
  'icons',
};

/// The link inside [uri], or null when it is not a link to the TickLO website.
/// [site] is the website address (Env.siteUrl); other hosts are ignored. A plain
/// http link to the same host counts (WhatsApp makes those from a typed address).
WebLink? parseWebLink(Uri uri, {required Uri site}) {
  final sameScheme = uri.scheme == site.scheme || (site.scheme == 'https' && uri.scheme == 'http');
  if (!sameScheme || uri.host.toLowerCase() != site.host.toLowerCase()) return null;
  if (uri.hasPort && uri.port != site.port) return null;
  final page = uri.replace(scheme: site.scheme);
  final p = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (p.isEmpty) return const AppPageLink(AppRoutes.events);

  final section = p[0];
  if (_browserOnlySections.contains(section) || _webOnlySections.contains(section)) return WebPageLink(page);
  // Everything below is put into an app path, so it must look like a slug or an id.
  if (!p.every(_slug.hasMatch)) return const AppPageLink(AppRoutes.events);
  final second = p.length > 1 ? p[1] : null;
  final id = second != null && _id.hasMatch(second) ? second : null;

  switch (section) {
    case 'e' when p.length >= 3:
      final session = p.length == 5 && (p[3] == 's' || p[3] == 'register') ? p[4] : null;
      final code = normalizeRefCode(uri.queryParameters['ref']);
      return EventLink(p[1], p[2], session: session, ref: code != null && isValidRefCode(code) ? code : null);
    case 'e' || 's' when second != null:
      return SocietyLink(second);
    case 's' || 'societies':
      return const AppPageLink(AppRoutes.societiesTab);
    case 'me':
      return switch (p) {
        ['me', 'tickets', final t, ...] when _id.hasMatch(t) => AppPageLink(AppRoutes.ticket(t), needsLogin: true),
        ['me', 'history', ...] => const AppPageLink(AppRoutes.myHistory, needsLogin: true),
        ['me', 'profile', ...] => const AppPageLink(AppRoutes.editProfile, needsLogin: true),
        ['me', 'ambassador', ...] => const AppPageLink(AppRoutes.myAmbassador, needsLogin: true),
        // My tickets asks for a login itself.
        _ => const AppPageLink(AppRoutes.tickets),
      };
    case 'checkout':
      return id == null ? const AppPageLink(AppRoutes.tickets) : AppPageLink(AppRoutes.order(id), needsLogin: true);
    case 'login':
      return const AppPageLink(AppRoutes.login);
    case 'signup':
      return const AppPageLink(AppRoutes.signup);
    case 'scan' when id != null:
      return AppPageLink(AppRoutes.scanDoors(id), needsLogin: true);
    case 'sell' when id != null:
      final promote = p.length > 2 && p[2] == 'promote';
      return AppPageLink(promote ? AppRoutes.promote(id) : AppRoutes.desk(id), needsLogin: true);
    case 'event-day' || 'scan' || 'sell':
      return const AppPageLink(AppRoutes.eventDay, needsLogin: true);
    // Organizer screens (D-133, D-135): the Organize tab, register, invitations,
    // a society's home and its events (an event page without an app screen
    // offers the website itself) and the society pages (team, payment accounts,
    // profile, history; D-138).
    case 'org':
      return switch (p) {
        ['org'] => const AppPageLink(AppRoutes.organize, needsLogin: true),
        ['org', 'new'] => const AppPageLink(AppRoutes.registerSociety, needsLogin: true),
        ['org', 'invitations'] => const AppPageLink(AppRoutes.invitations, needsLogin: true),
        ['org', final society] => AppPageLink(AppRoutes.orgHome(society), needsLogin: true),
        ['org', final society, final page] when AppRoutes.societyPages.contains(page) => AppPageLink(
          AppRoutes.orgPage(society, page),
          needsLogin: true,
        ),
        ['org', final society, 'events', 'new'] => AppPageLink(AppRoutes.newEvent(society), needsLogin: true),
        ['org', _, 'events', final event, ...] when event != 'new' => AppPageLink(
          AppRoutes.fromWebPath(uri.path)!,
          needsLogin: true,
        ),
        _ => WebPageLink(page),
      };
    // TickLO admin (D-141): the same pages in the app. Everyone else sees
    // "TickLO team only", and the website checks is_admin on every action.
    case 'admin':
      final keep = {
        for (final e in uri.queryParameters.entries)
          if (_adminQuery.contains(e.key)) e.key: e.value,
      };
      return AppPageLink(
        Uri(path: '/${p.take(3).join('/')}', queryParameters: keep.isEmpty ? null : keep).toString(),
        needsLogin: true,
      );
    case 'manage':
      return AppPageLink(id == null ? AppRoutes.mySessions : AppRoutes.manageSession(id), needsLogin: true);
    default:
      // /events, /not-allowed, /offline, or an address that is not a page: Explore.
      return const AppPageLink(AppRoutes.events);
  }
}

/// "ali-10 " → "ALI10" (same as normalizeCode in web/lib/referrals.ts and SQL normalize_code).
String? normalizeRefCode(String? code) {
  final c = (code ?? '').replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
  return c.isEmpty ? null : c;
}

bool isValidRefCode(String? code) => RegExp(r'^[A-Z0-9]{3,16}$').hasMatch(code ?? '');
