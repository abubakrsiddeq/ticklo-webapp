import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/router/web_links.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';

/// The link the app was started with is opened once per app run, even if this
/// provider is built again.
bool _initialLinkHandled = false;

/// D-132: opens TickLO website links (event and society pages) inside the app.
/// Watched once in app.dart. Login links (com.bkrtechsolutions.ticklo://) are
/// left to Supabase, which listens to the same stream.
final webLinksProvider = Provider<void>((ref) {
  final router = ref.watch(routerProvider);
  final links = AppLinks();
  final site = Uri.parse(Env.siteUrl);

  Future<void> open(WebLink link) async {
    String path;
    try {
      path = await resolveWebLink(link, ref.read(eventPageRepositoryProvider), ref.read(appPrefsProvider));
    } catch (_) {
      // Offline or the lookup failed: the society page shows its own "try again".
      path = AppRoutes.society(switch (link) {
        SocietyLink(:final orgSlug) => orgSlug,
        EventLink(:final orgSlug) => orgSlug,
      });
    }
    unawaited(router.push<void>(path));
  }

  // Android and iOS can report the same link twice (start link and stream).
  Uri? last;
  DateTime? lastAt;
  void handle(Uri? uri) {
    if (uri == null) return;
    final now = DateTime.now();
    if (uri == last && lastAt != null && now.difference(lastAt!) < const Duration(seconds: 3)) return;
    final link = parseWebLink(uri, site: site);
    if (link == null) return;
    last = uri;
    lastAt = now;
    unawaited(open(link));
  }

  final sub = links.uriLinkStream.listen(handle, onError: (Object _) {});
  ref.onDispose(() => sub.cancel());

  // Supabase subscribes to the stream first and receives the start link there,
  // so the link that started the app is read separately (after the first frame,
  // when the router is on screen).
  if (!_initialLinkHandled) {
    _initialLinkHandled = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      unawaited(links.getInitialLink().then(handle, onError: (Object _) {}));
    });
  }
});

/// The app screen for [link]. An event that no longer exists (or moved) opens its
/// society's page, so a link never ends on an error.
Future<String> resolveWebLink(WebLink link, EventPageRepository repo, AppPrefs prefs) async {
  switch (link) {
    case SocietyLink(:final orgSlug):
      return AppRoutes.society(orgSlug);
    case EventLink(:final orgSlug, :final eventSlug, :final session, :final ref):
      final eventId = await repo.eventIdOf(orgSlug, eventSlug);
      if (eventId == null) return AppRoutes.society(orgSlug);
      if (ref != null) {
        // AMB-03/AMB-04: remember the ambassador for 7 days and count the open once a day.
        await prefs.rememberReferral(eventId, ref);
        if (await prefs.firstReferralOpenToday(eventId, ref)) repo.trackReferralClick(eventId, ref).ignore();
      }
      if (session == null) return AppRoutes.eventDetails(eventId);
      final s = await repo.sessionOf(eventId, session);
      if (s == null) return AppRoutes.eventDetails(eventId);
      return s.isCompetition ? AppRoutes.competition(eventId, s.id) : AppRoutes.session(eventId, s.id);
  }
}
