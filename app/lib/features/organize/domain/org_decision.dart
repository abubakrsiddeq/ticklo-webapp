// D-077 society history: the approvals and rejections of a society and its
// events, as web/lib/decisions.ts and the org_decision_history RPC.

/// The chips on the History screen (design 109). TickLO reviews = the society
/// and event reviews; Teams & apps = team registrations and ambassador
/// applications.
enum HistoryFilter { all, reviews, payments, teams }

enum HistoryResult { all, approved, rejected }

/// approved / rejected = a decision; step = what happened in between.
enum DecisionOutcome { approved, rejected, step }

typedef DecisionMeta = ({String kind, String title, DecisionOutcome outcome});

/// The organizer side of DECISION_ACTIONS (ORG_DECISION_KINDS), with titles
/// that read on their own in a list.
const orgDecisionActions = <String, DecisionMeta>{
  'org.register': (kind: 'societies', title: 'Society registered', outcome: DecisionOutcome.step),
  'org.resubmit': (kind: 'societies', title: 'Society sent for review again', outcome: DecisionOutcome.step),
  'org.approve': (kind: 'societies', title: 'Society approved by TickLO', outcome: DecisionOutcome.approved),
  'org.reject': (kind: 'societies', title: 'Society sent back by TickLO', outcome: DecisionOutcome.rejected),
  'org.suspend': (kind: 'societies', title: 'Society suspended', outcome: DecisionOutcome.rejected),
  'org.restore': (kind: 'societies', title: 'Society restored', outcome: DecisionOutcome.approved),
  'org.delete': (kind: 'societies', title: 'Society deleted', outcome: DecisionOutcome.rejected),
  'event.submit': (kind: 'events', title: 'Event sent for review', outcome: DecisionOutcome.step),
  'event.approve': (kind: 'events', title: 'Event approved by TickLO', outcome: DecisionOutcome.approved),
  'event.reject': (kind: 'events', title: 'Event sent back for edit', outcome: DecisionOutcome.rejected),
  'event.cancel': (kind: 'events', title: 'Event cancelled', outcome: DecisionOutcome.rejected),
  'event.unpublish': (kind: 'events', title: 'Event unpublished', outcome: DecisionOutcome.rejected),
  'event.delete': (kind: 'events', title: 'Event deleted', outcome: DecisionOutcome.rejected),
  'event.sales_pause': (kind: 'events', title: 'Sales paused', outcome: DecisionOutcome.rejected),
  'event.sales_resume': (kind: 'events', title: 'Sales resumed', outcome: DecisionOutcome.approved),
  'order.approve': (kind: 'payments', title: 'Payment approved', outcome: DecisionOutcome.approved),
  'order.reject': (kind: 'payments', title: 'Payment rejected', outcome: DecisionOutcome.rejected),
  'order.cancel_by_buyer': (kind: 'payments', title: 'Booking cancelled by buyer', outcome: DecisionOutcome.step),
  'order.refund': (kind: 'payments', title: 'Payment refunded', outcome: DecisionOutcome.rejected),
  'team.approve': (kind: 'teams', title: 'Team registration approved', outcome: DecisionOutcome.approved),
  'team.reject': (kind: 'teams', title: 'Team registration rejected', outcome: DecisionOutcome.rejected),
  'ambassador.approve': (kind: 'ambassadors', title: 'Ambassador accepted', outcome: DecisionOutcome.approved),
  'ambassador.reject': (kind: 'ambassadors', title: 'Ambassador not accepted', outcome: DecisionOutcome.rejected),
};

const _filterKinds = {
  HistoryFilter.reviews: {'societies', 'events'},
  HistoryFilter.payments: {'payments'},
  HistoryFilter.teams: {'teams', 'ambassadors'},
};

/// The audit actions for a chip and result (orgDecisionActions); an event's
/// history leaves out the society itself.
List<String> historyActions(HistoryFilter filter, HistoryResult result, {bool forEvent = false}) => [
  for (final MapEntry(key: action, value: m) in orgDecisionActions.entries)
    if (!(forEvent && m.kind == 'societies') &&
        (filter == HistoryFilter.all || _filterKinds[filter]!.contains(m.kind)) &&
        (result == HistoryResult.all ||
            (result == HistoryResult.approved
                ? m.outcome == DecisionOutcome.approved
                : m.outcome == DecisionOutcome.rejected)))
      action,
];

/// Strip what would break the search (cleanSearch).
String cleanHistorySearch(String q) {
  final s = q.replaceAll(RegExp(r'[%*,()\\"]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length > 80 ? s.substring(0, 80) : s;
}

/// One row of the society history.
class OrgDecision {
  const OrgDecision({
    required this.id,
    required this.action,
    required this.createdAt,
    this.actorName,
    this.byTicklo = false,
    this.eventId,
    this.eventName,
    this.subject,
    this.extra,
    this.reason,
    this.orderId,
  });

  final int id;
  final String action;
  final DateTime createdAt;
  final String? actorName;
  final bool byTicklo;
  final String? eventId;
  final String? eventName;

  /// The society, event, order reference (TL-…), team or applicant.
  final String? subject;

  /// The buyer of an order or the competition of a team.
  final String? extra;
  final String? reason;
  final String? orderId;

  DecisionMeta? get meta => orgDecisionActions[action];
  String get kind => meta?.kind ?? 'events';
  String get title => meta?.title ?? action;

  /// The title with the order reference: "Payment approved (TL-048213)".
  String get heading => kind == 'payments' && subject?.isNotEmpty == true ? '$title ($subject)' : title;
  DecisionOutcome get outcome => meta?.outcome ?? DecisionOutcome.step;

  /// "Was rejected for" on a resubmission, otherwise "Reason".
  String get reasonLabel => action == 'org.resubmit' ? 'Was rejected for' : 'Reason';

  /// "By Hamza Ali", "By the TickLO team" or "By the system".
  String get by => actorName == null ? 'By the system' : 'By ${byTicklo ? 'the TickLO team' : actorName}';

  /// The line under the title: what it was about.
  String detail({required bool forEvent}) {
    final parts = <String>[
      if (subject?.trim().isNotEmpty == true && kind != 'events' && kind != 'payments') subject!.trim(),
      if (extra?.trim().isNotEmpty == true) extra!.trim(),
      if (!forEvent && eventName?.trim().isNotEmpty == true) eventName!.trim(),
    ];
    if (kind == 'events' && parts.isEmpty && !forEvent && subject != null) parts.add(subject!);
    return parts.join(' · ');
  }

  factory OrgDecision.fromRow(Map<String, dynamic> r) => OrgDecision(
    id: (r['id'] as num).toInt(),
    action: r['action'] as String,
    createdAt: DateTime.parse(r['created_at'] as String),
    actorName: r['actor_name'] as String?,
    byTicklo: r['by_ticklo'] == true,
    eventId: r['event_id'] as String?,
    eventName: r['event_name'] as String?,
    subject: r['subject'] as String?,
    extra: r['extra'] as String?,
    reason: (r['reason'] as String?)?.trim(),
    orderId: r['order_id'] as String?,
  );
}
