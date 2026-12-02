/// One line of the leaderboard (top 10, names shortened by the server).
class BoardLine {
  const BoardLine({required this.rank, required this.name, required this.tickets, required this.me});
  final int rank;
  final String name;
  final int tickets;
  final bool me;
}

/// A reward the society promises at a number of tickets (AMB-06).
class Milestone {
  const Milestone({required this.tickets, required this.reward});
  final int tickets;
  final String reward;
}

/// My numbers for one event (my_ambassador_stats, AMB-05).
class AmbassadorStats {
  const AmbassadorStats({
    required this.eventId,
    required this.eventName,
    required this.eventSlug,
    required this.orgSlug,
    required this.startsAt,
    required this.endsAt,
    required this.posterUrl,
    required this.code,
    required this.clicks,
    required this.onlineTickets,
    required this.paperSold,
    required this.creditedTickets,
    required this.pendingTickets,
    required this.revenuePaisa,
    required this.rewardPaisa,
    required this.paidPaisa,
    required this.rank,
    required this.ambassadors,
    required this.board,
    required this.leaderboardOn,
    required this.creditOn,
    required this.discountType,
    required this.discountValue,
    required this.milestones,
  });

  final String eventId;
  final String eventName;
  final String eventSlug;
  final String orgSlug;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? posterUrl;
  final String code;
  final int clicks;
  final int onlineTickets;
  final int paperSold;
  final int creditedTickets;
  final int pendingTickets;
  final int revenuePaisa;
  final int rewardPaisa;
  final int paidPaisa;
  final int? rank;
  final int ambassadors;
  final List<BoardLine> board;
  final bool leaderboardOn;

  /// approved (payment approved) or scanned (only when scanned at the gate).
  final String creditOn;
  final String discountType;
  final num discountValue;
  final List<Milestone> milestones;

  int get duePaisa => (rewardPaisa - paidPaisa).clamp(0, 1 << 31);

  /// "Rs 100 off" / "10% off" for friends, or null.
  String? get discountLabel => switch (discountType) {
    'fixed' => 'Rs ${(discountValue / 100).round()} off',
    'percent' => '${discountValue.toStringAsFixed(discountValue % 1 == 0 ? 0 : 1)}% off',
    _ => null,
  };

  /// Next milestone, progress 0..1 and tickets left (web: milestoneProgress).
  ({Milestone? next, double progress, int left, List<Milestone> reached}) get milestoneProgress {
    final sorted = [...milestones]..sort((a, b) => a.tickets.compareTo(b.tickets));
    final reached = sorted.where((m) => creditedTickets >= m.tickets).toList();
    final next = sorted.where((m) => creditedTickets < m.tickets).firstOrNull;
    final prev = reached.isEmpty ? 0 : reached.last.tickets;
    final progress = next == null ? 1.0 : ((creditedTickets - prev) / (next.tickets - prev)).clamp(0.0, 1.0);
    return (next: next, progress: progress, left: next == null ? 0 : next.tickets - creditedTickets, reached: reached);
  }

  factory AmbassadorStats.fromJson(Map<String, dynamic> j) {
    final me = j['me'] as Map<String, dynamic>? ?? const {};
    final event = j['event'] as Map<String, dynamic>? ?? const {};
    final settings = j['settings'] as Map<String, dynamic>? ?? const {};
    int n(Object? v) => (v as num?)?.toInt() ?? 0;
    return AmbassadorStats(
      eventId: event['id'] as String? ?? '',
      eventName: event['name'] as String? ?? '',
      eventSlug: event['slug'] as String? ?? '',
      orgSlug: event['org_slug'] as String? ?? '',
      startsAt: DateTime.tryParse(event['starts_at'] as String? ?? '') ?? DateTime.now(),
      endsAt: DateTime.tryParse(event['ends_at'] as String? ?? '') ?? DateTime.now(),
      posterUrl: event['poster_url'] as String?,
      code: me['ref_code'] as String? ?? '',
      clicks: n(me['clicks']),
      onlineTickets: n(me['online_tickets']),
      paperSold: n(me['paper_sold']),
      creditedTickets: n(me['credited_tickets']),
      pendingTickets: n(me['pending_tickets']),
      revenuePaisa: n(me['credited_revenue_paisa']),
      rewardPaisa: n(me['reward_paisa']),
      paidPaisa: n(me['paid_paisa']),
      rank: (me['rank'] as num?)?.toInt(),
      ambassadors: n(j['ambassadors']),
      board: [
        for (final b in (j['board'] as List? ?? const []).whereType<Map<String, dynamic>>())
          BoardLine(
            rank: n(b['rank']),
            name: b['name'] as String? ?? '',
            tickets: n(b['tickets']),
            me: b['me'] == true,
          ),
      ],
      leaderboardOn: settings['leaderboard'] != false,
      creditOn: settings['credit_on'] as String? ?? 'approved',
      discountType: settings['discount_type'] as String? ?? 'none',
      discountValue: settings['discount_value'] as num? ?? 0,
      milestones: [
        for (final m in (settings['milestones'] as List? ?? const []).whereType<Map<String, dynamic>>())
          Milestone(tickets: n(m['tickets']), reward: m['reward'] as String? ?? ''),
      ],
    );
  }
}
