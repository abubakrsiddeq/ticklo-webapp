import 'package:ticklo/features/organize/domain/event_stats.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';

/// D-133: the organizer dashboard rules, the same as the website's
/// lib/org-nav.ts (D-096/D-097), so the app and the website agree.

enum EventStage { setup, review, selling, eventDay, ended, cancelled }

const _day = Duration(days: 1);

/// Where the event is in its life; the overview shows what matters at that stage.
EventStage eventStage(OrgEvent e, DateTime now) {
  if (e.status == 'cancelled') return EventStage.cancelled;
  if (e.status == 'draft' || e.status == 'rejected') return EventStage.setup;
  if (e.status == 'pending_review') return EventStage.review;
  if (now.isAfter(e.endsAt)) return EventStage.ended;
  if (!now.isBefore(e.startsAt.subtract(_day))) return EventStage.eventDay;
  return EventStage.selling;
}

/// Live and upcoming (soonest first), drafts, past and cancelled (latest first).
({List<OrgEvent> upcoming, List<OrgEvent> drafts, List<OrgEvent> past}) splitEvents(
  List<OrgEvent> events,
  DateTime now,
) {
  final upcoming = <OrgEvent>[], drafts = <OrgEvent>[], past = <OrgEvent>[];
  for (final e in events) {
    if (e.isDraft) {
      drafts.add(e);
    } else if (e.status == 'cancelled' || e.endsAt.isBefore(now)) {
      past.add(e);
    } else {
      upcoming.add(e);
    }
  }
  upcoming.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  drafts.sort((a, b) => a.startsAt.compareTo(b.startsAt));
  past.sort((a, b) => b.startsAt.compareTo(a.startsAt));
  return (upcoming: upcoming, drafts: drafts, past: past);
}

/// The step a draft still needs before it can be sent ([where] is the setup page).
enum SetupPlace { schedule, tickets, accounts }

({String label, SetupPlace place})? nextSetupStep(String format, SetupCounts c) {
  if (format == 'festival' && c.sessions == 0) return (label: 'Add sessions', place: SetupPlace.schedule);
  if (format == 'competition' && c.competitions == 0) {
    return (label: 'Set up the competition', place: SetupPlace.schedule);
  }
  if (c.tickets == 0) {
    return (label: format == 'festival' ? 'Add passes or tickets' : 'Add ticket types', place: SetupPlace.tickets);
  }
  if (c.paidTickets > 0 && c.accounts == 0) return (label: 'Choose a payment account', place: SetupPlace.accounts);
  return null;
}

enum TaskTone { urgent, todo, info }

enum TaskKind { payments, fix, draft, eventDay, report }

/// One line of "To-do list" on Organize home.
class DashboardTask {
  const DashboardTask({
    required this.kind,
    required this.tone,
    required this.title,
    required this.detail,
    required this.action,
    required this.event,
    this.place,
  });
  final TaskKind kind;
  final TaskTone tone;
  final String title;
  final String detail;
  final String action;
  final OrgEvent event;
  final SetupPlace? place;
}

/// The most urgent first. [canSubmit] is false while the society itself waits for approval.
List<DashboardTask> dashboardTasks(List<OrgEvent> events, DateTime now, {bool canSubmit = true}) {
  final tasks = <DashboardTask>[];
  for (final e in events) {
    if (e.pending > 0) {
      tasks.add(
        DashboardTask(
          kind: TaskKind.payments,
          tone: TaskTone.urgent,
          title: '${e.pending} payment${e.pending == 1 ? '' : 's'} to check',
          detail: '${e.name}: students are waiting for their tickets.',
          action: 'Check',
          event: e,
        ),
      );
    }
    final stage = eventStage(e, now);
    if (stage == EventStage.setup) {
      final next = nextSetupStep(e.format, e.setup);
      if (e.status == 'rejected') {
        final note = e.reviewNote?.trim();
        tasks.add(
          DashboardTask(
            kind: TaskKind.fix,
            tone: TaskTone.urgent,
            title: 'TickLO sent ${e.name} back',
            detail: 'Reason: ${note?.isNotEmpty == true ? note : 'see the event'}. Fix it and send it again.',
            action: 'Fix',
            event: e,
          ),
        );
      } else if (e.startsAt.isAfter(now)) {
        tasks.add(
          DashboardTask(
            kind: TaskKind.draft,
            tone: TaskTone.todo,
            title: next != null
                ? 'Next: ${next.label.toLowerCase()}'
                : canSubmit
                ? 'Ready to send for approval'
                : 'Ready once your society is approved',
            detail: '${e.name} is a draft. Nobody can buy tickets yet.',
            action: next != null ? 'Continue' : (canSubmit ? 'Send' : 'Open'),
            event: e,
            place: next?.place,
          ),
        );
      }
    } else if (stage == EventStage.eventDay) {
      tasks.add(
        DashboardTask(
          kind: TaskKind.eventDay,
          tone: TaskTone.todo,
          title: 'Event day: ${e.name}',
          detail: 'Open the gate link and add your gate volunteers.',
          action: 'Event day',
          event: e,
        ),
      );
    } else if (stage == EventStage.ended && now.difference(e.endsAt) < const Duration(days: 7)) {
      tasks.add(
        DashboardTask(
          kind: TaskKind.report,
          tone: TaskTone.info,
          title: 'Report ready: ${e.name}',
          detail: 'See the money collected and the gate numbers.',
          action: 'View',
          event: e,
        ),
      );
    }
  }
  tasks.sort((a, b) => a.tone.index.compareTo(b.tone.index));
  return tasks;
}

enum DotTone { live, waiting, draft, back, off }

/// The small coloured dot next to an event.
({DotTone tone, String label}) eventDot(String status) => switch (status) {
  'published' => (tone: DotTone.live, label: 'Live'),
  'pending_review' => (tone: DotTone.waiting, label: 'Waiting for approval'),
  'rejected' => (tone: DotTone.back, label: 'Sent back'),
  'cancelled' => (tone: DotTone.off, label: 'Cancelled'),
  _ => (tone: DotTone.draft, label: 'Draft'),
};

/// Good morning / afternoon / evening in Pakistan time.
String greeting(DateTime now) {
  final h = now.toUtc().add(const Duration(hours: 5)).hour;
  if (h >= 5 && h < 12) return 'Good morning';
  if (h >= 12 && h < 17) return 'Good afternoon';
  return 'Good evening';
}

/// A ticket type as the setup checklist sees it.
typedef SetupType = ({String id, int pricePaisa, bool allSessions, bool forRegistration});

/// A session as the setup checklist sees it.
typedef SetupSession = ({String id, String kind, bool passAccess});

String _n(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// FES-15 (D-045, D-087): the steps to get a draft live, the same as the
/// website's lib/queries/setup.ts. [opened] are the sessions that a
/// one-session ticket opens (ticket_type_sessions).
List<SetupStep> setupSteps({
  required String format,
  required String status,
  required List<SetupType> types,
  required List<SetupSession> sessions,
  required int accounts,
  required Set<String> opened,
}) {
  final tickets = types.where((t) => !t.forRegistration).toList();
  final passes = tickets.where((t) => t.allSessions).length;
  final sessionTickets = tickets.length - passes;
  final comps = sessions.where((s) => s.kind == 'competition').length;
  final others = sessions.length - comps;
  final paid = types.any((t) => t.pricePaisa > 0);
  final noWayIn = sessions
      .where((s) => s.kind != 'competition' && !opened.contains(s.id) && !(s.passAccess && passes > 0))
      .length;
  final submitted = status == 'pending_review' || status == 'published';

  const details = SetupStep(
    key: 'details',
    label: 'Event details',
    detail: 'Name, dates, venue, poster',
    done: true,
    page: 'details',
  );
  final payment = SetupStep(
    key: 'payment',
    label: 'Payment accounts',
    detail: !paid
        ? 'Not needed, everything is free so far'
        : accounts > 0
        ? '${_n(accounts, 'account')} shown to buyers'
        : 'Choose where buyers send money',
    done: !paid || accounts > 0,
    page: 'tickets',
  );
  final submit = SetupStep(
    key: 'submit',
    label: 'Send for approval',
    detail: status == 'pending_review'
        ? 'Waiting for TickLO'
        : status == 'rejected'
        ? 'Fix it and send again'
        : 'TickLO checks every event before it goes live',
    done: submitted,
    page: 'tickets',
  );

  if (format == 'festival') {
    return [
      details,
      SetupStep(
        key: 'sessions',
        label: 'Sessions',
        detail: sessions.isNotEmpty
            ? '$others sessions${comps > 0 ? ' + $comps competitions' : ''}'
            : 'Add workshops, competitions, nights, talks',
        done: sessions.isNotEmpty,
        page: 'schedule',
      ),
      SetupStep(
        key: 'tickets',
        label: 'Passes & tickets',
        detail: noWayIn > 0
            ? '${_n(noWayIn, 'session')} with no way in yet'
            : tickets.isNotEmpty
            ? '${_n(passes, 'pass', 'passes')}, ${_n(sessionTickets, 'ticket')} for one event'
            : "Set a price in each session's form, or add a pass",
        done: (tickets.isNotEmpty && noWayIn == 0) || (comps > 0 && others == 0),
        page: noWayIn > 0 ? 'schedule' : 'tickets',
      ),
      payment,
      submit,
    ];
  }
  if (format == 'competition') {
    return [
      details,
      SetupStep(
        key: 'competition',
        label: 'Competition setup',
        detail: comps > 0
            ? '${_n(comps, 'competition')} taking registrations'
            : 'Team size, entry fee, max teams, shortlisting',
        done: comps > 0,
        page: 'schedule',
      ),
      SetupStep(
        key: 'tickets',
        label: 'Audience tickets',
        detail: tickets.isNotEmpty ? _n(tickets.length, 'ticket type') : 'Only if spectators need a ticket',
        done: tickets.isNotEmpty,
        optional: true,
        page: 'tickets',
      ),
      payment,
      submit,
    ];
  }
  return [
    details,
    SetupStep(
      key: 'tickets',
      label: 'Ticket types',
      detail: tickets.isNotEmpty ? _n(tickets.length, 'ticket type') : 'e.g. General, VIP, Student',
      done: tickets.isNotEmpty,
      page: 'tickets',
    ),
    payment,
    submit,
  ];
}

/// The Tickets page's name (ticketsTabLabel on the website).
String ticketsLabel(String format) => format == 'festival' ? 'Passes & tickets' : 'Tickets';
