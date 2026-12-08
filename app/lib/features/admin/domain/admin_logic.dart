import 'package:ticklo/features/organize/domain/org_decision.dart';

/// TickLO admin (D-084, D-141): the website's admin pages as plain models.
/// Reads go straight to Supabase as the admin (RLS lets `is_admin()` read
/// everything); every change runs the website's own admin action.

typedef Json = Map<String, dynamic>;

List<Json> rowsOf(Object? x) => [for (final e in (x as List? ?? const [])) (e as Map).cast<String, dynamic>()];
int intOf(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
DateTime? dateOf(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// `orders(count)` style aggregate from PostgREST.
int countOf(Object? rel) => rel is List && rel.isNotEmpty ? intOf((rel.first as Map)['count']) : 0;

/// admin_overview (ADM-09).
class AdminOverview {
  const AdminOverview({
    this.pendingSocieties = 0,
    this.pendingEvents = 0,
    this.openDisputes = 0,
    this.duplicateFlags = 0,
    this.failedEmails7d = 0,
    this.users = 0,
    this.societies = 0,
    this.suspendedSocieties = 0,
    this.liveEvents = 0,
    this.pausedEvents = 0,
    this.eventsThisWeek = 0,
    this.ticketsThisWeek = 0,
    this.revenueThisWeekPaisa = 0,
  });

  final int pendingSocieties;
  final int pendingEvents;
  final int openDisputes;
  final int duplicateFlags;
  final int failedEmails7d;
  final int users;
  final int societies;
  final int suspendedSocieties;
  final int liveEvents;
  final int pausedEvents;
  final int eventsThisWeek;
  final int ticketsThisWeek;
  final int revenueThisWeekPaisa;

  int get waiting => pendingSocieties + pendingEvents;

  factory AdminOverview.fromJson(Object? data) {
    final j = data is Map ? data.cast<String, dynamic>() : const <String, dynamic>{};
    return AdminOverview(
      pendingSocieties: intOf(j['pending_societies']),
      pendingEvents: intOf(j['pending_events']),
      openDisputes: intOf(j['open_disputes']),
      duplicateFlags: intOf(j['duplicate_flags']),
      failedEmails7d: intOf(j['failed_emails_7d']),
      users: intOf(j['users']),
      societies: intOf(j['societies']),
      suspendedSocieties: intOf(j['suspended_societies']),
      liveEvents: intOf(j['live_events']),
      pausedEvents: intOf(j['paused_events']),
      eventsThisWeek: intOf(j['events_this_week']),
      ticketsThisWeek: intOf(j['tickets_this_week']),
      revenueThisWeekPaisa: intOf(j['revenue_this_week_paisa']),
    );
  }
}

/// "Waiting 28h" from when a request came in.
int hoursWaiting(DateTime since, DateTime now) => now.difference(since).inHours;

/// One line of an audit log (decisions, history).
class AuditEntry {
  const AuditEntry({
    required this.id,
    required this.action,
    required this.createdAt,
    this.actorId,
    this.actor,
    this.targetType,
    this.targetId,
    this.details = const {},
  });

  final int id;
  final String action;
  final DateTime createdAt;
  final String? actorId;
  final String? actor;
  final String? targetType;
  final String? targetId;
  final Json details;

  factory AuditEntry.fromRow(Json r, [Map<String, String> names = const {}]) {
    final actor = r['actor_id'] as String?;
    return AuditEntry(
      id: intOf(r['id']),
      action: r['action'] as String? ?? '',
      createdAt: DateTime.parse(r['created_at'] as String),
      actorId: actor,
      actor: actor == null ? null : names[actor],
      targetType: r['target_type'] as String?,
      targetId: r['target_id'] as String?,
      details: r['details'] is Map ? (r['details'] as Map).cast<String, dynamic>() : const {},
    );
  }

  /// The reason written with a decision, if any (decisionReason on the website).
  String? get reason {
    for (final k in const ['reason', 'note', 'why', 'reject_reason']) {
      final v = details[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  /// "Approved", "Suspended" (the website's DECISION_ACTIONS labels).
  String get label => adminDecisionLabels[action] ?? orgDecisionActions[action]?.title ?? action;

  /// Who did it: an admin's name, "Deleted account" or "system".
  String get by => actorId == null ? 'system' : (actor ?? 'Deleted account');
}

/// Decision labels for kinds the society screens do not show.
const adminDecisionLabels = <String, String>{
  'university.request': 'University requested',
  'university.approve': 'University approved',
  'university.merge': 'University merged',
  'university.delete': 'University deleted',
  'dispute.resolve': 'Dispute resolved',
  'user.suspend': 'Account suspended',
  'user.restore': 'Account restored',
  'user.delete': 'Account deleted',
};

/// The decisions log chips (design 119).
enum DecisionsFilter {
  all('All', []),
  approvals('Approvals', ['org.approve', 'org.reject', 'event.approve', 'event.reject', 'university.approve']),
  disputes('Disputes', ['dispute.resolve', 'order.refund']),
  suspensions('Suspensions', [
    'org.suspend',
    'org.restore',
    'org.delete',
    'user.suspend',
    'user.restore',
    'user.delete',
    'event.cancel',
    'event.unpublish',
    'event.sales_pause',
  ]);

  const DecisionsFilter(this.label, this.actions);
  final String label;
  final List<String> actions;

  /// Every decision action for "All".
  List<String> get list => this == all
      ? [
          ...orgDecisionActions.keys.where((a) => orgDecisionActions[a]!.outcome != DecisionOutcome.step),
          ...adminDecisionLabels.keys.where((a) => a != 'university.request'),
        ]
      : actions;
}

/// Earlier decisions shown next to a request only when one was a real
/// decision (not just "registered" / "sent for review"), as on the website.
List<AuditEntry> requestHistory(List<AuditEntry> entries) =>
    entries.any((e) => orgDecisionActions[e.action]?.outcome != DecisionOutcome.step) ? entries : const [];

/// A society waiting for review (ADM-01).
class PendingOrg {
  const PendingOrg({
    required this.id,
    required this.slug,
    required this.name,
    required this.type,
    required this.createdAt,
    this.about,
    this.links = const {},
    this.proofPath,
    this.university,
    this.universityPending = false,
    this.creator,
    this.head,
    this.history = const [],
  });

  final String id;
  final String slug;
  final String name;
  final String type;
  final DateTime createdAt;
  final String? about;
  final Map<String, String> links;
  final String? proofPath;
  final String? university;
  final bool universityPending;

  /// Who registered it: name · email · phone.
  final ({String? name, String? email, String? phone})? creator;
  final ({String name, String? phone, String? email, bool isSubmitter})? head;
  final List<AuditEntry> history;
}

/// An event waiting for review (ADM-02).
class PendingEvent {
  const PendingEvent({
    required this.id,
    required this.slug,
    required this.name,
    required this.orgSlug,
    required this.orgName,
    required this.orgStatus,
    required this.startsAt,
    required this.endsAt,
    required this.format,
    required this.visibility,
    this.venue,
    this.capacity,
    this.description,
    this.submittedAt,
    this.ticketTypes = const [],
    this.history = const [],
  });

  final String id;
  final String slug;
  final String name;
  final String orgSlug;
  final String orgName;
  final String orgStatus;
  final DateTime startsAt;
  final DateTime endsAt;
  final String format;
  final String visibility;
  final String? venue;
  final int? capacity;
  final String? description;
  final DateTime? submittedAt;
  final List<({String name, int pricePaisa, int quantity, bool card})> ticketTypes;
  final List<AuditEntry> history;
}

/// What kind of search an order lookup is (ADM-03, the website's rules).
enum OrderQueryKind { id, ref, email, phone, name }

({OrderQueryKind kind, String value})? classifyOrderQuery(String raw) {
  final clean = raw.trim().replaceAll(RegExp('[%,()]'), '');
  if (clean.isEmpty) return null;
  if (RegExp(r'^[0-9a-f-]{36}$', caseSensitive: false).hasMatch(clean)) return (kind: OrderQueryKind.id, value: clean);
  if (RegExp(r'^tl-?\d+$', caseSensitive: false).hasMatch(clean)) {
    return (kind: OrderQueryKind.ref, value: clean.replaceFirst(RegExp('^tl-?', caseSensitive: false), ''));
  }
  if (clean.contains('@')) return (kind: OrderQueryKind.email, value: clean.toLowerCase());
  if (RegExp(r'^[+\d\s-]{6,}$').hasMatch(clean)) {
    final d = clean.replaceAll(RegExp(r'\D'), '');
    return (kind: OrderQueryKind.phone, value: d.length > 10 ? d.substring(d.length - 10) : d);
  }
  return (kind: OrderQueryKind.name, value: clean);
}

/// One order in a list (search, a user's orders, disputes).
class AdminOrderRow {
  const AdminOrderRow({
    required this.id,
    required this.refCode,
    required this.status,
    required this.totalPaisa,
    required this.createdAt,
    this.buyerName,
    this.buyerEmail,
    this.buyerPhone,
    this.eventName,
    this.ticketCount = 0,
    this.refunded = false,
  });

  final String id;
  final String refCode;
  final String status;
  final int totalPaisa;
  final DateTime createdAt;
  final String? buyerName;
  final String? buyerEmail;
  final String? buyerPhone;
  final String? eventName;
  final int ticketCount;
  final bool refunded;

  factory AdminOrderRow.fromRow(Json r) => AdminOrderRow(
    id: r['id'] as String,
    refCode: r['ref_code'] as String? ?? '',
    status: r['status'] as String? ?? '',
    totalPaisa: intOf(r['total_paisa']),
    createdAt: DateTime.parse(r['created_at'] as String),
    buyerName: r['buyer_name'] as String?,
    buyerEmail: r['buyer_email'] as String?,
    buyerPhone: r['buyer_phone'] as String?,
    eventName: (r['events'] as Map?)?['name'] as String?,
    ticketCount: intOf(r['ticket_count']),
    refunded: r['refunded_at'] != null,
  );
}

/// An open dispute (ADM-04).
class AdminDispute {
  const AdminDispute({
    required this.id,
    required this.message,
    required this.status,
    required this.createdAt,
    this.order,
    this.adminNote,
  });
  final String id;
  final String message;
  final String status;
  final DateTime createdAt;
  final AdminOrderRow? order;
  final String? adminNote;

  bool get open => status == 'open';

  factory AdminDispute.fromRow(Json r) {
    final o = r['orders'] as Map?;
    return AdminDispute(
      id: r['id'] as String,
      message: r['message'] as String? ?? '',
      status: r['status'] as String? ?? 'open',
      createdAt: DateTime.parse(r['created_at'] as String),
      adminNote: r['admin_note'] as String?,
      order: o == null
          ? null
          : AdminOrderRow(
              id: o['id'] as String,
              refCode: o['ref_code'] as String? ?? '',
              status: o['status'] as String? ?? '',
              totalPaisa: intOf(o['total_paisa']),
              createdAt: DateTime.parse(r['created_at'] as String),
              buyerName: o['buyer_name'] as String?,
              eventName: (o['events'] as Map?)?['name'] as String?,
            ),
    );
  }
}

/// A payment flagged as a possible duplicate (ADM-05).
class DuplicateFlag {
  const DuplicateFlag({
    required this.id,
    required this.createdAt,
    required this.reasons,
    required this.order,
    this.transactionId,
    this.orgName,
    this.userId,
    this.userEmail,
    this.userSuspended = false,
  });
  final String id;
  final DateTime createdAt;
  final List<String> reasons;
  final AdminOrderRow order;
  final String? transactionId;
  final String? orgName;
  final String? userId;
  final String? userEmail;
  final bool userSuspended;

  /// "same TID, same screenshot".
  String get why => reasons.map((r) => r == 'transaction_id' ? 'same TID' : 'same screenshot').join(', ');
}

/// An account whose payments were rejected again and again (ADM-05).
class RepeatRejection {
  const RepeatRejection({
    required this.userId,
    required this.count,
    this.name,
    this.email,
    this.phone,
    this.lastAt,
    this.suspended = false,
  });
  final String userId;
  final int count;
  final String? name;
  final String? email;
  final String? phone;
  final DateTime? lastAt;
  final bool suspended;

  factory RepeatRejection.fromRow(Json r) => RepeatRejection(
    userId: r['user_id'] as String,
    count: intOf(r['rejected_count']),
    name: r['full_name'] as String?,
    email: r['email'] as String?,
    phone: r['phone'] as String?,
    lastAt: dateOf(r['last_rejected_at']),
    suspended: r['is_suspended'] == true,
  );
}

/// A person in the directory (ADM-06).
class AdminUserRow {
  const AdminUserRow({
    required this.id,
    required this.createdAt,
    this.name,
    this.email,
    this.phone,
    this.isAdmin = false,
    this.suspended = false,
    this.suspendedReason,
    this.deletionRequestedAt,
    this.deletedAt,
    this.roles = const [],
  });
  final String id;
  final DateTime createdAt;
  final String? name;
  final String? email;
  final String? phone;
  final bool isAdmin;
  final bool suspended;
  final String? suspendedReason;
  final DateTime? deletionRequestedAt;
  final DateTime? deletedAt;

  /// "LUMS Music Society (Member)".
  final List<String> roles;

  String get display => name?.trim().isNotEmpty == true ? name! : (email ?? 'No name yet');

  /// Active, Suspended, Deleted or Deletion asked.
  String get state => deletedAt != null
      ? 'Deleted'
      : suspended
      ? 'Suspended'
      : deletionRequestedAt != null
      ? 'Deletion asked'
      : 'Active';

  factory AdminUserRow.fromRow(Json r) => AdminUserRow(
    id: r['id'] as String,
    createdAt: DateTime.parse(r['created_at'] as String),
    name: r['full_name'] as String?,
    email: r['email'] as String?,
    phone: r['phone'] as String?,
    isAdmin: r['is_admin'] == true,
    suspended: r['is_suspended'] == true,
    suspendedReason: r['suspended_reason'] as String?,
    deletionRequestedAt: dateOf(r['deletion_requested_at']),
    deletedAt: dateOf(r['deleted_at']),
    roles: [
      for (final m in rowsOf(r['organization_members']))
        '${(m['organizations'] as Map?)?['name'] ?? 'Society'} (${roleName(m['role'] as String?)})',
    ],
  );
}

String roleName(String? role) => switch (role) {
  'owner' => 'Owner',
  'member' => 'Member',
  'scanner' => 'Gate volunteer',
  _ => role ?? 'Member',
};

/// One society role of a user.
typedef Membership = ({
  String orgId,
  String orgName,
  String? orgSlug,
  String? orgStatus,
  bool orgDeleted,
  String role,
  DateTime? since,
});

/// One user with everything the admin can change (ADM-06, D-037).
class AdminUserDetail {
  const AdminUserDetail({
    required this.user,
    required this.memberships,
    required this.orders,
    required this.ticketCount,
    required this.hasRecords,
    required this.universities,
    required this.orgsToAdd,
    required this.isMe,
    this.universityId,
  });
  final AdminUserRow user;
  final List<Membership> memberships;
  final List<AdminOrderRow> orders;
  final int ticketCount;

  /// Orders, tickets, proofs, disputes or societies: deleting keeps those.
  final bool hasRecords;
  final List<({String id, String label})> universities;
  final List<({String id, String name})> orgsToAdd;
  final bool isMe;
  final String? universityId;
}

/// One event in the admin lists (D-084).
class AdminEventRow {
  const AdminEventRow({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    this.salesPausedAt,
    this.salesPausedReason,
    this.orgId,
    this.orgName,
    this.orgSlug,
    this.orgLive = true,
    this.orders = 0,
    this.hasBookings = false,
  });

  final String id;
  final String name;
  final String slug;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final DateTime? salesPausedAt;
  final String? salesPausedReason;
  final String? orgId;
  final String? orgName;
  final String? orgSlug;

  /// The society is not deleted (its dashboard can be opened).
  final bool orgLive;
  final int orders;

  /// Orders, tickets, printed batches or team registrations: cannot be deleted.
  final bool hasBookings;

  static const select =
      'id, name, slug, status, starts_at, ends_at, sales_paused_at, sales_paused_reason, '
      'orders(count), tickets(count), print_batches(count), team_registrations(count)';

  factory AdminEventRow.fromRow(Json r, {Json? org}) {
    final o = org ?? (r['organizations'] as Map?)?.cast<String, dynamic>();
    final bookings =
        countOf(r['orders']) + countOf(r['tickets']) + countOf(r['print_batches']) + countOf(r['team_registrations']);
    return AdminEventRow(
      id: r['id'] as String,
      name: r['name'] as String? ?? 'Event',
      slug: r['slug'] as String? ?? '',
      status: r['status'] as String? ?? 'draft',
      startsAt: DateTime.parse(r['starts_at'] as String),
      endsAt: DateTime.parse(r['ends_at'] as String),
      salesPausedAt: dateOf(r['sales_paused_at']),
      salesPausedReason: r['sales_paused_reason'] as String?,
      orgId: o?['id'] as String?,
      orgName: o?['name'] as String?,
      orgSlug: o?['slug'] as String?,
      orgLive: o == null || o['deleted_at'] == null,
      orders: countOf(r['orders']),
      hasBookings: bookings > 0,
    );
  }

  bool upcoming(DateTime now) => endsAt.isAfter(now);
  bool get published => status == 'published';

  /// What the admin may do (EventAdminActions on the website).
  bool canPause(DateTime now) => published && upcoming(now);
  bool get canUnpublish => published && !hasBookings;
  bool canCancel(DateTime now) => published && upcoming(now);
  bool get canDelete => !hasBookings;
}

/// The directory's event filters (the website's Events page).
enum AdminEventFilter {
  upcoming('Upcoming'),
  paused('Sales paused'),
  pendingReview('Waiting'),
  draft('Drafts'),
  past('Past'),
  cancelled('Cancelled'),
  all('All');

  const AdminEventFilter(this.label);
  final String label;
}

/// A society in the directory.
class AdminSocietyRow {
  const AdminSocietyRow({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
    required this.createdAt,
    this.type,
    this.deletedAt,
    this.suspendedReason,
    this.university,
    this.owner,
    this.events = 0,
  });
  final String id;
  final String name;
  final String slug;
  final String status;
  final DateTime createdAt;
  final String? type;
  final DateTime? deletedAt;
  final String? suspendedReason;
  final String? university;
  final String? owner;
  final int events;

  bool get deleted => deletedAt != null;

  factory AdminSocietyRow.fromRow(Json r) {
    final uni = r['universities'] as Map?;
    final owner = rowsOf(r['organization_members']).where((m) => m['role'] == 'owner').firstOrNull;
    final p = owner?['profiles'] as Map?;
    return AdminSocietyRow(
      id: r['id'] as String,
      name: r['name'] as String? ?? 'Society',
      slug: r['slug'] as String? ?? '',
      status: r['status'] as String? ?? 'pending',
      createdAt: DateTime.parse(r['created_at'] as String),
      type: r['type'] as String?,
      deletedAt: dateOf(r['deleted_at']),
      suspendedReason: r['suspended_reason'] as String?,
      university: (uni?['short_name'] as String?)?.isNotEmpty == true ? uni!['short_name'] as String : uni?['name'] as String?,
      owner: p == null ? null : (p['full_name'] as String? ?? p['email'] as String?),
      events: (r['events'] as List?)?.length ?? 0,
    );
  }
}

/// Society status filters (the website's Societies page).
enum AdminSocietyFilter {
  all('All', ''),
  approved('Approved', 'approved'),
  pending('Pending', 'pending'),
  suspended('Suspended', 'suspended'),
  rejected('Rejected', 'rejected'),
  deleted('Deleted', 'deleted');

  const AdminSocietyFilter(this.label, this.key);
  final String label;
  final String key;
}

/// User filters (the website's Users page).
enum AdminUserFilter {
  all('All', ''),
  suspended('Suspended', 'suspended'),
  deletion('Deletion asked', 'deletion'),
  deleted('Deleted', 'deleted');

  const AdminUserFilter(this.label, this.key);
  final String label;
  final String key;
}

/// A society member as the admin sees them.
typedef SocietyMember = ({
  String userId,
  String? name,
  String? email,
  String? phone,
  bool suspended,
  String role,
});

/// A society's payment account on the admin page.
typedef AdminAccount = ({String id, String label, String? title, String? number, bool active});

String accountKindLabel(String? kind, String? bank) => switch (kind) {
  'bank' => bank?.trim().isNotEmpty == true ? bank! : 'Bank',
  'jazzcash' => 'JazzCash',
  'easypaisa' => 'Easypaisa',
  'raast' => 'Raast',
  _ => kind ?? 'Account',
};

/// One society with everything the admin can change (D-084).
class AdminSocietyDetail {
  const AdminSocietyDetail({
    required this.id,
    required this.name,
    required this.slug,
    required this.status,
    required this.type,
    required this.createdAt,
    required this.members,
    required this.events,
    required this.accounts,
    required this.log,
    required this.universities,
    this.universityId,
    this.university,
    this.deletedAt,
    this.deletedReason,
    this.suspendedAt,
    this.suspendedReason,
  });
  final String id;
  final String name;
  final String slug;
  final String status;
  final String type;
  final DateTime createdAt;
  final List<SocietyMember> members;
  final List<AdminEventRow> events;
  final List<AdminAccount> accounts;
  final List<AuditEntry> log;
  final List<({String id, String label})> universities;
  final String? universityId;
  final String? university;
  final DateTime? deletedAt;
  final String? deletedReason;
  final DateTime? suspendedAt;
  final String? suspendedReason;

  bool get deleted => deletedAt != null;
  bool get live => !deleted;
  bool get hasSales => events.any((e) => e.hasBookings);
  int upcoming(DateTime now) => events.where((e) => e.published && e.upcoming(now)).length;
  bool get hasOwner => members.any((m) => m.role == 'owner');
}

/// One payment proof on the admin order page.
class AdminProof {
  const AdminProof({
    required this.id,
    required this.status,
    required this.createdAt,
    this.transactionId,
    this.senderName,
    this.paidTo,
    this.imageHash,
    this.rejectReason,
    this.duplicate = false,
    this.duplicateReasons = const [],
    this.duplicateOrders = const [],
    this.screenshotPath,
    this.cardPath,
  });
  final String id;
  final String status;
  final DateTime createdAt;
  final String? transactionId;
  final String? senderName;
  final String? paidTo;
  final String? imageHash;
  final String? rejectReason;
  final bool duplicate;
  final List<String> duplicateReasons;
  final List<({String id, String ref})> duplicateOrders;
  final String? screenshotPath;
  final String? cardPath;
}

/// One ticket of an order with its scans.
class AdminTicket {
  const AdminTicket({
    required this.id,
    required this.code,
    required this.status,
    required this.typeName,
    this.holder,
    this.scans = const [],
  });
  final String id;
  final String code;
  final String status;
  final String typeName;
  final String? holder;

  /// "7:42 PM · camera · ok · Gate 1".
  final List<({DateTime at, String method, String result, String? device})> scans;
}

/// An order with its full history (ADM-03, ADM-04).
class AdminOrderDetail {
  const AdminOrderDetail({
    required this.row,
    required this.eventName,
    required this.eventSlug,
    required this.eventStatus,
    required this.orgName,
    required this.orgSlug,
    required this.items,
    required this.proofs,
    required this.tickets,
    required this.audit,
    required this.disputes,
    required this.organizers,
    this.discountPaisa = 0,
    this.promoCode,
    this.ambassador,
    this.submittedAt,
    this.decidedAt,
    this.rejectReason,
    this.refundedAt,
    this.refundNote,
    this.buyer,
  });
  final AdminOrderRow row;
  final String eventName;
  final String eventSlug;
  final String eventStatus;
  final String orgName;
  final String orgSlug;

  /// "2x Early Bird, 1x VIP".
  final String items;
  final List<AdminProof> proofs;
  final List<AdminTicket> tickets;
  final List<AuditEntry> audit;
  final List<AdminDispute> disputes;
  final List<({String name, String role, String? email, String? phone})> organizers;
  final int discountPaisa;
  final String? promoCode;
  final String? ambassador;
  final DateTime? submittedAt;
  final DateTime? decidedAt;
  final String? rejectReason;
  final DateTime? refundedAt;
  final String? refundNote;
  final ({String id, String? name, String? email, String? phone, bool suspended})? buyer;

  String get status => row.status;
  bool get canDecide => status == 'under_review';
  bool get canResend => status == 'approved';
  bool get canRefund => (status == 'approved' || status == 'under_review') && refundedAt == null && row.totalPaisa > 0;
}

/// A university typed under "Other" (D-057).
class UniversityRequest {
  const UniversityRequest({
    required this.id,
    required this.name,
    required this.createdAt,
    this.shortName,
    this.city,
    this.emailDomain,
    this.requester,
    this.students = 0,
    this.societies = 0,
  });
  final String id;
  final String name;
  final DateTime createdAt;
  final String? shortName;
  final String? city;
  final String? emailDomain;
  final String? requester;
  final int students;
  final int societies;
}

/// A campus ambassador and what they brought (campus_ambassador_stats).
class CampusAmbassador {
  const CampusAmbassador({
    required this.userId,
    required this.code,
    required this.active,
    this.name,
    this.email,
    this.university,
    this.universityId,
    this.societies = 0,
    this.approvedSocieties = 0,
    this.publishedEvents = 0,
    this.paidTickets = 0,
  });
  final String userId;
  final String code;
  final bool active;
  final String? name;
  final String? email;
  final String? university;
  final String? universityId;
  final int societies;
  final int approvedSocieties;
  final int publishedEvents;
  final int paidTickets;

  factory CampusAmbassador.fromRow(Json r, {String? universityId}) => CampusAmbassador(
    userId: r['user_id'] as String,
    code: r['code'] as String? ?? '',
    active: r['active'] != false,
    name: r['full_name'] as String?,
    email: r['email'] as String?,
    university: r['university'] as String?,
    universityId: universityId,
    societies: intOf(r['societies']),
    approvedSocieties: intOf(r['approved_societies']),
    publishedEvents: intOf(r['published_events']),
    paidTickets: intOf(r['paid_tickets']),
  );
}

/// One sent (or failed) email (email_log).
class EmailLogEntry {
  const EmailLogEntry({
    required this.id,
    required this.to,
    required this.template,
    required this.status,
    required this.createdAt,
    this.subject,
    this.error,
    this.relatedId,
  });
  final int id;
  final String to;
  final String template;
  final String status;
  final DateTime createdAt;
  final String? subject;
  final String? error;
  final String? relatedId;

  /// Emails the website can send again from the log.
  static const resendable = {'order-confirmed', 'payment-instructions', 'payment-rejected', 'team-decision'};
  bool get canResend => status == 'failed' && resendable.contains(template) && relatedId != null;

  factory EmailLogEntry.fromRow(Json r) => EmailLogEntry(
    id: intOf(r['id']),
    to: r['to_email'] as String? ?? '',
    template: r['template'] as String? ?? '',
    status: r['status'] as String? ?? 'sent',
    createdAt: DateTime.parse(r['created_at'] as String),
    subject: r['subject'] as String?,
    error: r['error'] as String?,
    relatedId: r['related_id'] as String?,
  );
}

/// The announcement banner (site_settings).
class SiteSettings {
  const SiteSettings({
    this.announcement = '',
    this.tone = 'info',
    this.active = false,
    this.updatedAt,
    this.updatedBy,
    this.appMinBuild,
    this.appMaintenance,
  });
  final String announcement;
  final String tone;
  final bool active;
  final DateTime? updatedAt;
  final String? updatedBy;

  /// D-142: app builds below this must update; a maintenance message.
  final int? appMinBuild;
  final String? appMaintenance;
}

/// The reason rule of every admin action: 3 to 1000 characters.
String? reasonProblem(String v, {int min = 3}) {
  final t = v.trim();
  if (t.length < min) return 'Give a reason';
  if (t.length > 1000) return 'Keep it under 1000 characters';
  return null;
}

/// The website's society link rule.
String? slugProblem(String v) {
  final s = v.trim().toLowerCase();
  if (s.length < 2) return 'At least 2 characters';
  if (s.length > 60) return 'Up to 60 characters';
  if (!RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(s)) {
    return 'Small letters, numbers and dashes only, e.g. lums-music-society';
  }
  return null;
}
