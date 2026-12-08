import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/utils/formatters.dart';

// D-043 ambassadors, promo codes and rewards for organizers: the same data and
// rules as web/lib/queries/ambassadors.ts and web/lib/referrals.ts.

int _n(Object? v) => (v as num?)?.toInt() ?? 0;

/// One ambassador of an event with their numbers (ambassador_summary RPC).
class AmbassadorRow {
  const AmbassadorRow({
    required this.sellerId,
    required this.name,
    required this.refCode,
    this.phone,
    this.userId,
    this.joinedVia = 'organizer',
    this.settled = false,
    this.clicks = 0,
    this.pendingTickets = 0,
    this.onlineTickets = 0,
    this.onlineCheckedIn = 0,
    this.discountPaisa = 0,
    this.paperSold = 0,
    this.paperUsed = 0,
    this.creditedTickets = 0,
    this.creditedRevenuePaisa = 0,
    this.rewardPaisa = 0,
    this.paidPaisa = 0,
    this.maxOrdersSamePhone = 0,
    this.rank = 0,
  });

  final String sellerId;
  final String name;
  final String refCode;
  final String? phone;

  /// Set when they have a TickLO account (they see their own numbers).
  final String? userId;

  /// organizer or application.
  final String joinedVia;

  /// Closed: the paper money is settled.
  final bool settled;
  final int clicks;
  final int pendingTickets;
  final int onlineTickets;
  final int onlineCheckedIn;
  final int discountPaisa;
  final int paperSold;
  final int paperUsed;
  final int creditedTickets;
  final int creditedRevenuePaisa;
  final int rewardPaisa;
  final int paidPaisa;
  final int maxOrdersSamePhone;
  final int rank;

  int get duePaisa => rewardDue(rewardPaisa, paidPaisa);

  /// 3+ orders from one phone for one ambassador is worth a look (SAME_PHONE_FLAG).
  bool get flagged => maxOrdersSamePhone >= 3;

  factory AmbassadorRow.fromRow(Map<String, dynamic> r) => AmbassadorRow(
    sellerId: r['seller_id'] as String,
    name: r['name'] as String? ?? 'Ambassador',
    refCode: r['ref_code'] as String? ?? '',
    phone: r['phone'] as String?,
    userId: r['user_id'] as String?,
    joinedVia: r['joined_via'] as String? ?? 'organizer',
    settled: r['settled_at'] != null,
    clicks: _n(r['clicks']),
    pendingTickets: _n(r['pending_tickets']),
    onlineTickets: _n(r['online_tickets']),
    onlineCheckedIn: _n(r['online_checked_in']),
    discountPaisa: _n(r['discount_paisa']),
    paperSold: _n(r['paper_sold']),
    paperUsed: _n(r['paper_used']),
    creditedTickets: _n(r['credited_tickets']),
    creditedRevenuePaisa: _n(r['credited_revenue_paisa']),
    rewardPaisa: _n(r['reward_paisa']),
    paidPaisa: _n(r['paid_paisa']),
    maxOrdersSamePhone: _n(r['max_orders_same_phone']),
    rank: _n(r['rank']),
  );
}

/// A reward the society promises at a number of counted tickets (AMB-06).
typedef ProgramMilestone = ({int tickets, String reward});

/// The ambassador program of an event (referral_settings). Fixed values are
/// paisa, percent values whole percent.
class ReferralSettings {
  const ReferralSettings({
    this.rewardType = 'none',
    this.rewardValue = 0,
    this.discountType = 'none',
    this.discountValue = 0,
    this.creditOn = 'approved',
    this.leaderboard = true,
    this.applicationsOpen = false,
    this.milestones = const [],
  });

  /// none, fixed or percent.
  final String rewardType;
  final int rewardValue;
  final String discountType;
  final int discountValue;

  /// approved or checked_in.
  final String creditOn;
  final bool leaderboard;
  final bool applicationsOpen;
  final List<ProgramMilestone> milestones;

  static const maxMilestones = 10;

  factory ReferralSettings.fromRow(Map<String, dynamic>? s) {
    if (s == null) return const ReferralSettings();
    final ms = s['milestones'];
    return ReferralSettings(
      rewardType: s['reward_type'] as String? ?? 'none',
      rewardValue: _n(s['reward_value']),
      discountType: s['discount_type'] as String? ?? 'none',
      discountValue: _n(s['discount_value']),
      creditOn: s['credit_on'] as String? ?? 'approved',
      leaderboard: s['leaderboard'] != false,
      applicationsOpen: s['applications_open'] == true,
      milestones: [
        if (ms is List)
          for (final m in ms)
            if (m is Map) (tickets: _n(m['tickets']), reward: '${m['reward'] ?? ''}'),
      ],
    );
  }
}

/// A promo code with how often it was used.
class PromoRow {
  const PromoRow({
    required this.id,
    required this.code,
    required this.discountType,
    required this.discountValue,
    this.maxUses,
    this.minTickets = 1,
    this.ticketTypeIds = const [],
    this.startsAt,
    this.endsAt,
    this.active = true,
    this.note,
    this.uses = 0,
    this.approved = 0,
    this.discountPaisa = 0,
  });

  final String id;
  final String code;

  /// fixed (paisa off each ticket) or percent.
  final String discountType;
  final int discountValue;
  final int? maxUses;
  final int minTickets;

  /// Empty: every ticket type.
  final List<String> ticketTypeIds;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool active;
  final String? note;

  /// Held, in review or approved orders.
  final int uses;
  final int approved;
  final int discountPaisa;

  /// A used code can only be turned off, so past orders stay right.
  bool get used => uses > 0 || approved > 0;
  bool ended(DateTime now) => endsAt != null && endsAt!.isBefore(now);

  factory PromoRow.fromRow(Map<String, dynamic> p, {int uses = 0, int approved = 0, int discountPaisa = 0}) =>
      PromoRow(
        id: p['id'] as String,
        code: p['code'] as String? ?? '',
        discountType: p['discount_type'] as String? ?? 'percent',
        discountValue: _n(p['discount_value']),
        maxUses: (p['max_uses'] as num?)?.toInt(),
        minTickets: (p['min_tickets'] as num?)?.toInt() ?? 1,
        ticketTypeIds: [for (final t in (p['ticket_type_ids'] as List? ?? const [])) '$t'],
        startsAt: p['starts_at'] is String ? DateTime.parse(p['starts_at'] as String) : null,
        endsAt: p['ends_at'] is String ? DateTime.parse(p['ends_at'] as String) : null,
        active: p['active'] != false,
        note: p['note'] as String?,
        uses: uses,
        approved: approved,
        discountPaisa: discountPaisa,
      );
}

/// A reward the society handed over (referral_payouts). 0 paisa = a gift.
class Payout {
  const Payout({required this.id, required this.sellerId, required this.amountPaisa, required this.createdAt, this.note});
  final String id;
  final String sellerId;
  final int amountPaisa;
  final DateTime createdAt;
  final String? note;

  bool get gift => amountPaisa == 0;

  factory Payout.fromRow(Map<String, dynamic> p) => Payout(
    id: p['id'] as String,
    sellerId: p['seller_id'] as String,
    amountPaisa: _n(p['amount_paisa']),
    createdAt: DateTime.parse(p['created_at'] as String),
    note: (p['note'] as String?)?.trim(),
  );
}

/// A student who asked to be an ambassador (ambassador_applications_for).
class AmbassadorApplication {
  const AmbassadorApplication({
    required this.id,
    required this.name,
    required this.status,
    required this.createdAt,
    this.phone,
    this.university,
    this.message,
    this.pastEvents = 0,
    this.pastTickets = 0,
  });
  final String id;
  final String name;
  final String status;
  final DateTime createdAt;
  final String? phone;
  final String? university;
  final String? message;
  final int pastEvents;
  final int pastTickets;

  bool get pending => status == 'pending';

  /// "Ambassador at 2 other events · brought 34 tickets" or a first-timer.
  String get record => pastEvents > 0
      ? 'Ambassador at $pastEvents other ${pastEvents == 1 ? 'event' : 'events'} · brought $pastTickets tickets'
      : 'First time as an ambassador';

  factory AmbassadorApplication.fromRow(Map<String, dynamic> a) => AmbassadorApplication(
    id: a['id'] as String,
    name: (a['full_name'] as String?)?.trim().isNotEmpty == true
        ? a['full_name'] as String
        : (a['email'] as String? ?? 'Student'),
    status: a['status'] as String? ?? 'pending',
    createdAt: DateTime.parse(a['created_at'] as String),
    phone: a['phone'] as String?,
    university: a['university'] as String?,
    message: (a['message'] as String?)?.trim(),
    pastEvents: _n(a['past_events']),
    pastTickets: _n(a['past_tickets']),
  );
}

/// Sums over every ambassador (the four tiles).
typedef AmbassadorTotals = ({
  int tickets,
  int revenuePaisa,
  int rewardPaisa,
  int paidPaisa,
  int pending,
  int onlineTickets,
  int paperTickets,
});

AmbassadorTotals ambassadorTotals(List<AmbassadorRow> rows) => (
  tickets: rows.fold(0, (s, r) => s + r.creditedTickets),
  revenuePaisa: rows.fold(0, (s, r) => s + r.creditedRevenuePaisa),
  rewardPaisa: rows.fold(0, (s, r) => s + r.rewardPaisa),
  paidPaisa: rows.fold(0, (s, r) => s + r.paidPaisa),
  pending: rows.fold(0, (s, r) => s + r.pendingTickets),
  onlineTickets: rows.fold(0, (s, r) => s + r.onlineTickets),
  paperTickets: rows.fold(0, (s, r) => s + r.paperSold),
);

/// Due = reward minus what was given, never below 0 (rewardDue).
int rewardDue(int rewardPaisa, int paidPaisa) => rewardPaisa - paidPaisa > 0 ? rewardPaisa - paidPaisa : 0;

/// "Rs 100 off each ticket" / "10% off" / null (discountLabel).
String? discountLabel(String type, int value) {
  if (value == 0 || type == 'none') return null;
  return type == 'percent' ? '$value% off' : '${formatPkr(value)} off each ticket';
}

/// "Rs 50 per ticket" / "5% of the money you bring" / null (rewardLabel).
String? rewardLabel(String type, int value) {
  if (value == 0 || type == 'none') return null;
  return type == 'percent' ? '$value% of the money they bring' : '${formatPkr(value)} per ticket';
}

/// Reached milestones, the next one and how many tickets are left (milestoneProgress).
({List<ProgramMilestone> reached, ProgramMilestone? next, int left}) milestoneProgress(
  List<ProgramMilestone> milestones,
  int tickets,
) {
  final sorted = [...milestones]..sort((a, b) => a.tickets.compareTo(b.tickets));
  final reached = sorted.where((m) => tickets >= m.tickets).toList();
  final next = sorted.where((m) => tickets < m.tickets).firstOrNull;
  return (reached: reached, next: next, left: next == null ? 0 : next.tickets - tickets);
}

/// The ambassador's share link: `/e/<society>/<event>?ref=ALI` (ambassadorPath).
String ambassadorUrl(String orgSlug, String eventSlug, String code) =>
    Env.site('/e/$orgSlug/$eventSlug?ref=${Uri.encodeQueryComponent(code)}').toString();

/// Digits for a wa.me link: 0300… → 92300… ('' when unusable; whatsappNumber).
String whatsappNumber(String? phone) {
  final d = (phone ?? '').replaceAll(RegExp(r'[\s\-().+]'), '');
  if (RegExp(r'^03\d{9}$').hasMatch(d)) return '92${d.substring(1)}';
  if (RegExp(r'^(00)?923\d{9}$').hasMatch(d)) return d.replaceFirst(RegExp('^00'), '');
  if (RegExp(r'^[1-9]\d{7,14}$').hasMatch(d)) return d;
  return '';
}

/// Organizer to ambassador: "here is your link and code", to their WhatsApp
/// number (ambassadorInviteWhatsApp).
Uri ambassadorInviteWhatsApp({
  required String name,
  required String? phone,
  required String eventName,
  required String link,
  required String code,
  String? dashboardUrl,
}) {
  final text = [
    'Assalam o Alaikum $name! Aap $eventName ke ambassador hain 🎉',
    '',
    'Aap ka link: $link',
    'Aap ka code: $code',
    '',
    'Is link se jo bhi ticket book karega woh aap ke naam count hoga.',
    if (dashboardUrl != null) 'Apni sales aur rank yahan dekhein (TickLO par login karke): $dashboardUrl',
  ].join('\n');
  return Uri.parse('https://wa.me/${whatsappNumber(phone)}?text=${Uri.encodeComponent(text)}');
}

/// "ALI-10 " → "ALI10" (normalizeCode); null when nothing is left.
String? normalizeCode(String code) {
  final c = code.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
  return c.isEmpty ? null : c;
}

bool isValidCode(String? code) => RegExp(r'^[A-Z0-9]{3,16}$').hasMatch(code ?? '');
