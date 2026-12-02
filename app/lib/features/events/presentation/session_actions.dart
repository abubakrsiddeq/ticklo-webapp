import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/features/events/domain/event_page.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';

/// The one action a session offers on the schedule (same words as the web):
/// Register / Apply / Full / Closed for competitions, Get ticket otherwise.
({String label, bool enabled}) sessionAction(EventPage page, FestivalSession s, DateTime now) {
  if (page.event.isCancelled || !page.event.endsAt.isAfter(now)) return (label: 'Closed', enabled: false);
  if (s.isCompetition) {
    if (!s.registrationOpen(now)) return (label: 'Closed', enabled: false);
    if (s.full) return (label: 'Full', enabled: true);
    return (label: s.needsApproval ? 'Apply' : 'Register', enabled: true);
  }
  if (!s.startsAt.isAfter(now)) return (label: 'Started', enabled: false);
  if (s.full) return (label: 'Full', enabled: false);
  final own = page.ticketTypes.any((t) => !t.allSessions && t.sessionIds.contains(s.id) && page.canBuy(t, now));
  final pass = s.passAccess && page.ticketTypes.any((t) => t.allSessions && page.canBuy(t, now));
  if (own || pass) return (label: 'Get ticket', enabled: true);
  return (label: 'View', enabled: true);
}

/// Where tapping a session goes: competition page or session page.
String sessionRoute(String eventId, FestivalSession s) =>
    s.isCompetition ? AppRoutes.competition(eventId, s.id) : AppRoutes.session(eventId, s.id);
