import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/account/data/history_repository.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/decision.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/waitlist_entry.dart';
import 'package:ticklo/features/notifications/domain/inbox.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// The organizer and admin parts of the inbox (D-142). Plain reads under the
/// existing rules: a team sees its own events' orders, admins the queue.
class InboxRepository {
  InboxRepository(this._db);
  final SupabaseClient _db;

  /// Payments waiting per event, and events TickLO sent back, for my societies.
  Future<({List<PaymentsAlert> payments, List<SentBackAlert> sentBack})> orgAlerts(List<Org> orgs) async {
    final live = [for (final o in orgs) if (o.isApproved) o];
    if (live.isEmpty) return (payments: const <PaymentsAlert>[], sentBack: const <SentBackAlert>[]);
    final slugOf = {for (final o in live) o.id: o.slug};
    final ids = slugOf.keys.toList();
    final r = await Future.wait<List<dynamic>>([
      _db
          .from('orders')
          .select('total_paisa, submitted_at, events!inner ( slug, name, org_id )')
          .eq('status', 'under_review')
          .inFilter('events.org_id', ids)
          .limit(500),
      _db
          .from('events')
          .select('slug, name, org_id, review_note, updated_at')
          .eq('status', 'rejected')
          .inFilter('org_id', ids)
          .order('updated_at', ascending: false)
          .limit(20),
    ]);
    final byEvent = <String, PaymentsAlert>{};
    for (final row in r[0].cast<Map<String, dynamic>>()) {
      final e = row['events'] as Map<String, dynamic>;
      final org = slugOf[e['org_id']];
      if (org == null) continue;
      final key = '$org/${e['slug']}';
      final at = row['submitted_at'] is String ? DateTime.parse(row['submitted_at'] as String) : null;
      final old = byEvent[key];
      final prev = old?.latest;
      final latest = prev == null || (at != null && at.isAfter(prev)) ? at : prev;
      byEvent[key] = (
        orgSlug: org,
        eventSlug: e['slug'] as String,
        eventName: e['name'] as String? ?? 'Event',
        count: (old?.count ?? 0) + 1,
        totalPaisa: (old?.totalPaisa ?? 0) + ((row['total_paisa'] as num?)?.toInt() ?? 0),
        latest: latest,
      );
    }
    return (
      payments: byEvent.values.toList(),
      sentBack: [
        for (final e in r[1].cast<Map<String, dynamic>>())
          if (slugOf[e['org_id']] != null)
            (
              orgSlug: slugOf[e['org_id']]!,
              eventSlug: e['slug'] as String,
              eventName: e['name'] as String? ?? 'Event',
              note: e['review_note'] as String?,
              at: DateTime.parse(e['updated_at'] as String),
            ),
      ],
    );
  }

  /// The admin queue: waiting societies and events, open disputes.
  Future<AdminAlert> adminAlert() async {
    final o = await _db.rpc<Object?>('admin_overview');
    final m = (o is List && o.isNotEmpty ? o.first : o) as Map? ?? const {};
    int n(String k) => (m[k] as num?)?.toInt() ?? 0;
    return (societies: n('pending_societies'), events: n('pending_events'), disputes: n('open_disputes'));
  }
}

final inboxRepositoryProvider = Provider((ref) => InboxRepository(ref.watch(supabaseClientProvider)));

/// Runs [f]; a part of the inbox that fails is left out instead of hiding all.
Future<T> _orElse<T>(Future<T> Function() f, T fallback) async {
  try {
    return await f();
  } on Object {
    return fallback;
  }
}

/// Every inbox line for the person logged in (D-142).
final inboxProvider = FutureProvider.autoDispose<List<InboxItem>>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return const [];
  final repo = ref.watch(inboxRepositoryProvider);
  final isAdmin = await _orElse(() async => (await ref.watch(profileProvider.future))?.isAdmin == true, false);
  final tickets = _orElse<MyTickets?>(() => ref.watch(myTicketsProvider.future), null);
  final decisions = _orElse<List<Decision>>(() => ref.watch(myHistoryProvider.future), const []);
  final waitlist = _orElse<List<WaitlistEntry>>(() => ref.watch(myWaitlistProvider.future), const []);
  final invites = _orElse<List<TeamInvite>>(() => ref.watch(myInvitesProvider.future), const []);
  final transfers = _orElse<List<OwnerTransferRequest>>(() => ref.watch(myTransfersProvider.future), const []);
  final org = _orElse<({List<PaymentsAlert> payments, List<SentBackAlert> sentBack})?>(
    () async => repo.orgAlerts(await ref.watch(myOrgsProvider.future)),
    null,
  );
  final admin = isAdmin ? _orElse<AdminAlert?>(repo.adminAlert, null) : Future<AdminAlert?>.value();
  final o = await org;
  return buildInbox(
    now: DateTime.now(),
    tickets: await tickets,
    decisions: await decisions,
    waitlist: await waitlist,
    invites: await invites,
    transfers: await transfers,
    payments: o?.payments ?? const [],
    sentBack: o?.sentBack ?? const [],
    admin: await admin,
  );
});

/// What was read, kept on the phone.
class InboxReadNotifier extends Notifier<InboxRead> {
  @override
  InboxRead build() {
    final p = ref.watch(appPrefsProvider);
    return InboxRead(at: p.inboxReadAt, liveKeys: p.inboxSeenLive);
  }

  Future<void> markAllRead(List<InboxItem> items) async {
    final now = DateTime.now().toUtc();
    final live = {for (final i in items) if (i.live) i.key};
    state = InboxRead(at: now, liveKeys: live);
    await ref.read(appPrefsProvider).markInboxRead(now, live);
  }
}

final inboxReadProvider = NotifierProvider<InboxReadNotifier, InboxRead>(InboxReadNotifier.new);

/// Unread lines for the bell and the Account menu.
final inboxUnreadProvider = Provider.autoDispose<int>((ref) {
  final items = ref.watch(inboxProvider).value ?? const [];
  return ref.watch(inboxReadProvider).unread(items);
});
