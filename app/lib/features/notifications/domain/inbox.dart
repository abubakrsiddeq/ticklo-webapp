import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/account/domain/decision.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart' show OwnerTransferRequest, TeamInvite;
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/domain/pending_order.dart';
import 'package:ticklo/features/tickets/domain/ticket.dart';

/// The inbox filter chips (design 120).
enum InboxGroup {
  tickets('My tickets'),
  organizer('Organizer'),
  team('TickLO team');

  const InboxGroup(this.label);
  final String label;
}

/// What an inbox line is about; the screen picks the icon and colour.
enum InboxKind {
  hold,
  approved,
  rejected,
  decision,
  waitlist,
  eventSoon,
  invite,
  payments,
  sentBack,
  adminReview,
  adminDisputes,
}

/// One line in the notifications inbox (D-142). Made on the phone from what
/// the app already reads (bookings, decisions, waitlists, invites, payments
/// to check, the admin queue); nothing new is stored on the server.
class InboxItem {
  const InboxItem({
    required this.key,
    required this.kind,
    required this.group,
    required this.title,
    required this.body,
    required this.at,
    this.link,
    this.go = false,
    this.live = false,
  });

  /// Stable id, also used to remember "read" for live lines.
  final String key;
  final InboxKind kind;
  final InboxGroup group;
  final String title;
  final String body;
  final DateTime at;

  /// The app screen to open.
  final String? link;

  /// Open [link] as a tab (go) instead of on top (push).
  final bool go;

  /// Something to do right now (a hold, a held waitlist ticket, payments to
  /// check, the admin queue): kept on top while it lasts.
  final bool live;
}

/// A society event with payments waiting for the team.
typedef PaymentsAlert = ({
  String orgSlug,
  String eventSlug,
  String eventName,
  int count,
  int totalPaisa,
  DateTime? latest,
});

/// An event TickLO sent back to the society.
typedef SentBackAlert = ({String orgSlug, String eventSlug, String eventName, String? note, DateTime at});

/// The TickLO team's queue.
typedef AdminAlert = ({int societies, int events, int disputes});

String _plural(int n, String one, [String? many]) => '$n ${n == 1 ? one : (many ?? '${one}s')}';

/// "now", "2m", "1h", "3d" (design 120).
String shortAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return 'now';
  if (d.inMinutes < 60) return '${d.inMinutes}m';
  if (d.inHours < 24) return '${d.inHours}h';
  if (d.inDays < 7) return '${d.inDays}d';
  return formatDay(at);
}

bool samePktDay(DateTime a, DateTime b) {
  final x = toPkt(a);
  final y = toPkt(b);
  return x.year == y.year && x.month == y.month && x.day == y.day;
}

/// Everything the inbox shows, newest first with live lines on top.
List<InboxItem> buildInbox({
  required DateTime now,
  MyTickets? tickets,
  List<Decision> decisions = const [],
  List<WaitlistEntry> waitlist = const [],
  List<TeamInvite> invites = const [],
  List<OwnerTransferRequest> transfers = const [],
  List<PaymentsAlert> payments = const [],
  List<SentBackAlert> sentBack = const [],
  AdminAlert? admin,
}) {
  final items = <InboxItem>[];

  // Holds that are still running: pay before the seats are released.
  for (final o in tickets?.pendingOrders ?? const <PendingOrder>[]) {
    final hold = o.holdExpiresAt;
    if (o.effectiveStatus(now) != 'awaiting_payment' || hold == null || !o.isActive(now)) continue;
    final left = hold.difference(now);
    items.add(
      InboxItem(
        key: 'hold:${o.id}',
        kind: InboxKind.hold,
        group: InboxGroup.tickets,
        title: left.inMinutes < 60
            ? 'Hold ends in ${_plural(left.inMinutes < 1 ? 1 : left.inMinutes, 'minute')}'
            : 'Hold ends at ${formatTime(hold)}',
        body: 'Pay ${formatPkr(o.totalPaisa)} and upload proof now to keep your ${o.eventName} seats.',
        at: now,
        link: AppRoutes.order(o.id),
        live: true,
      ),
    );
  }

  // A sold-out ticket held for me from the waitlist.
  for (final w in waitlist) {
    final until = w.offerExpiresAt;
    if (w.status != 'offered' || until == null || !until.isAfter(now)) continue;
    final mins = until.difference(now).inMinutes;
    items.add(
      InboxItem(
        key: 'w:${w.id}',
        kind: InboxKind.waitlist,
        group: InboxGroup.tickets,
        title: 'Waitlist spot opened',
        body:
            'A ${w.eventName} ticket (${w.targetName}) opened for you; claim it within '
            '${mins >= 60 ? '${(mins / 60).ceil()} hours' : _plural(mins < 1 ? 1 : mins, 'minute')}.',
        at: now,
        link: AppRoutes.tickets,
        go: true,
        live: true,
      ),
    );
  }

  // Decisions about my payments, reports, teams and applications.
  for (final d in decisions) {
    final subject = d.subject ?? '';
    final why = d.reason?.trim().isNotEmpty == true ? d.reason!.trim() : null;
    final (kind, body) = switch (d.action) {
      'order.approve' => (InboxKind.approved, 'Order $subject is confirmed, so open your QR pass for entry.'),
      'order.reject' => (
        InboxKind.rejected,
        '${why ?? 'The payment did not match'} on $subject; tap to see the reason or book again.',
      ),
      'order.cancel_by_buyer' => (InboxKind.decision, 'You cancelled $subject${d.eventName == null ? '' : ' for ${d.eventName}'}.'),
      'team.approve' => (
        InboxKind.approved,
        'Team $subject is in${d.extra == null ? '' : ' for ${d.extra}'}; check your schedule in My tickets.',
      ),
      'team.reject' => (InboxKind.rejected, 'Team $subject was not accepted${why == null ? '' : ': $why'}.'),
      'dispute.resolve' => (InboxKind.decision, '$subject: ${why ?? 'TickLO answered your report.'}'),
      'ambassador.approve' => (
        InboxKind.approved,
        'You are an ambassador for ${d.eventName ?? 'the event'}; share your link from My ambassador page.',
      ),
      'ambassador.reject' => (
        InboxKind.rejected,
        'Your application for ${d.eventName ?? 'the event'} was not accepted${why == null ? '' : ': $why'}.',
      ),
      _ => (InboxKind.decision, [d.eventName, subject].whereType<String>().where((s) => s.isNotEmpty).join(' · ')),
    };
    items.add(
      InboxItem(
        key: 'd:${d.id}',
        kind: kind,
        group: InboxGroup.tickets,
        title: d.label,
        body: body,
        at: d.createdAt,
        link: d.orderId != null
            ? AppRoutes.order(d.orderId!)
            : d.action.startsWith('ambassador.')
            ? AppRoutes.myAmbassador
            : AppRoutes.myHistory,
      ),
    );
  }

  // My events today and tomorrow (Pakistan time), once per event.
  final seen = <String>{};
  for (final t in tickets?.tickets ?? const <Ticket>[]) {
    final e = t.event;
    if (e.isCancelled || t.effectiveStatus != 'valid' || !e.startsAt.isAfter(now) || !seen.add(e.id)) continue;
    final today = samePktDay(e.startsAt, now);
    final tomorrow = samePktDay(e.startsAt, now.add(const Duration(days: 1)));
    if (!today && !tomorrow) continue;
    final arrived = e.startsAt.subtract(const Duration(hours: 24));
    items.add(
      InboxItem(
        key: 'soon:${e.id}',
        kind: InboxKind.eventSoon,
        group: InboxGroup.tickets,
        title: today ? 'Event today' : 'Event tomorrow',
        body:
            '${e.name} starts at ${formatTime(e.startsAt)}'
            '${t.requiresStudentCard ? '; bring your student card' : ''}.',
        at: arrived.isAfter(now) ? now : arrived,
        link: AppRoutes.ticket(t.id),
      ),
    );
  }

  // Society teams: invites, owner hand-overs, payments to check, sent back.
  for (final i in invites) {
    if (!i.expiresAt.isAfter(now)) continue;
    items.add(
      InboxItem(
        key: 'inv:${i.id}',
        kind: InboxKind.invite,
        group: InboxGroup.organizer,
        title: 'Team invite',
        body: '${i.orgName} invited you as ${i.roleLabel}; accept before ${formatDay(i.expiresAt)}.',
        at: i.createdAt ?? now,
        link: AppRoutes.invitations,
      ),
    );
  }
  for (final t in transfers) {
    if (!t.expiresAt.isAfter(now)) continue;
    items.add(
      InboxItem(
        key: 'own:${t.id}',
        kind: InboxKind.invite,
        group: InboxGroup.organizer,
        title: 'Become the owner?',
        body: '${t.orgName} wants to make you its owner; answer before ${formatDay(t.expiresAt)}.',
        at: now,
        link: AppRoutes.invitations,
        live: true,
      ),
    );
  }
  for (final p in payments) {
    if (p.count <= 0) continue;
    items.add(
      InboxItem(
        key: 'pay:${p.orgSlug}/${p.eventSlug}:${p.count}',
        kind: InboxKind.payments,
        group: InboxGroup.organizer,
        title: '${_plural(p.count, 'payment')} to check',
        body: 'New proofs (${formatPkr(p.totalPaisa)}) arrived for ${p.eventName}; review them in Payments.',
        at: p.latest ?? now,
        link: AppRoutes.orgEvent(p.orgSlug, p.eventSlug, 'payments'),
        live: true,
      ),
    );
  }
  for (final s in sentBack) {
    items.add(
      InboxItem(
        key: 'back:${s.orgSlug}/${s.eventSlug}:${s.at.millisecondsSinceEpoch}',
        kind: InboxKind.sentBack,
        group: InboxGroup.organizer,
        title: 'Event sent back',
        body: s.note?.trim().isNotEmpty == true
            ? '${s.note!.trim()} Then send ${s.eventName} again.'
            : 'TickLO sent ${s.eventName} back; fix it and send it again.',
        at: s.at,
        link: AppRoutes.orgEvent(s.orgSlug, s.eventSlug),
      ),
    );
  }

  // The TickLO team's queue.
  if (admin != null) {
    final waiting = admin.societies + admin.events;
    if (waiting > 0) {
      items.add(
        InboxItem(
          key: 'adm:wait:${admin.societies}:${admin.events}',
          kind: InboxKind.adminReview,
          group: InboxGroup.team,
          title: '${_plural(waiting, 'request')} to review',
          body:
              '${_plural(admin.societies, 'society', 'societies')} and ${_plural(admin.events, 'event')} '
              'are waiting; open Admin Approvals to check them.',
          at: now,
          link: AppRoutes.adminPage('approvals'),
          live: true,
        ),
      );
    }
    if (admin.disputes > 0) {
      items.add(
        InboxItem(
          key: 'adm:disp:${admin.disputes}',
          kind: InboxKind.adminDisputes,
          group: InboxGroup.team,
          title: _plural(admin.disputes, 'open dispute'),
          body: 'Students reported problems with orders; answer them in Disputes & fraud.',
          at: now,
          link: AppRoutes.adminPage('fraud'),
          live: true,
        ),
      );
    }
  }

  items.sort((a, b) {
    if (a.live != b.live) return a.live ? -1 : 1;
    return b.at.compareTo(a.at);
  });
  return items;
}

/// What was read: a time for normal lines and the keys of live lines.
class InboxRead {
  const InboxRead({this.at, this.liveKeys = const {}});
  final DateTime? at;
  final Set<String> liveKeys;

  bool isUnread(InboxItem i) => i.live ? !liveKeys.contains(i.key) : (at == null || i.at.isAfter(at!));

  int unread(List<InboxItem> items) => items.where(isUnread).length;
}
