import 'package:flutter/foundation.dart';

/// D-132: a TickLO website link the app opens itself (Android App Links, iOS
/// Universal Links). Only event and society pages: checkout, login, email
/// links and dashboards stay on the website. Keep in step with APP_PATHS in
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

final _slug = RegExp(r'^[A-Za-z0-9-]{1,100}$');

/// The link inside [uri], or null when it is not a TickLO page the app opens.
/// [site] is the website address (Env.siteUrl); links to any other host are ignored.
WebLink? parseWebLink(Uri uri, {required Uri site}) {
  if (uri.scheme != site.scheme || uri.host.toLowerCase() != site.host.toLowerCase()) return null;
  if (uri.hasPort && uri.port != site.port) return null;
  final p = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (p.isEmpty || !p.every(_slug.hasMatch)) return null;
  if (p[0] == 's' && p.length == 2) return SocietyLink(p[1]);
  if (p[0] != 'e' || p.length < 3) return null;
  final session = p.length == 5 && (p[3] == 's' || p[3] == 'register') ? p[4] : null;
  final code = normalizeRefCode(uri.queryParameters['ref']);
  return EventLink(p[1], p[2], session: session, ref: code != null && isValidRefCode(code) ? code : null);
}

/// "ali-10 " → "ALI10" (same as normalizeCode in web/lib/referrals.ts and SQL normalize_code).
String? normalizeRefCode(String? code) {
  final c = (code ?? '').replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
  return c.isEmpty ? null : c;
}

bool isValidRefCode(String? code) => RegExp(r'^[A-Z0-9]{3,16}$').hasMatch(code ?? '');
