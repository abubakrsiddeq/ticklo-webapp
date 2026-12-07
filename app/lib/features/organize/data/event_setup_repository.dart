import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/booking/domain/form_field_def.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';

/// Everything the event details form edits (ORG-04).
class EventForm {
  const EventForm({
    required this.id,
    required this.slug,
    required this.name,
    required this.format,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.visibility,
    required this.ticketFields,
    required this.formLocked,
    this.description,
    this.venue,
    this.posterUrl,
    this.capacity,
    this.maxPerOrder,
  });

  final String id;
  final String slug;
  final String name;
  final String format;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final String visibility;
  final String? description;
  final String? venue;
  final String? posterUrl;
  final int? capacity;
  final int? maxPerOrder;

  /// D-069: the details asked on every ticket (single and competition events).
  final List<FormFieldDef> ticketFields;

  /// Tickets were booked: fields can be hidden, not removed.
  final bool formLocked;
}

/// A ticket type on the Tickets screen (getEditorTicketTypes on the website).
class EditorTicket {
  const EditorTicket({
    required this.id,
    required this.name,
    required this.pricePaisa,
    required this.quantity,
    required this.requiresCard,
    required this.allSessions,
    required this.sessionIds,
    required this.booked,
    required this.taken,
    this.description,
    this.saleStartsAt,
    this.saleEndsAt,
    this.earlyPricePaisa,
    this.earlyUntil,
    this.registrationFor,
  });

  final String id;
  final String name;
  final String? description;
  final int pricePaisa;
  final int quantity;
  final DateTime? saleStartsAt;
  final DateTime? saleEndsAt;
  final bool requiresCard;
  final int? earlyPricePaisa;
  final DateTime? earlyUntil;
  final bool allSessions;
  final List<String> sessionIds;

  /// Someone booked it (or it is printed): price and sessions are locked (ORG-07).
  final bool booked;
  final int taken;

  /// The competition this entry ticket belongs to (set in the competition's form).
  final String? registrationFor;

  bool get isPass => allSessions && registrationFor == null;
}

/// A society payment account and whether this event shows it.
typedef EventAccount = ({PaymentAccount account, bool shown});

/// One session as the Schedule screen edits it (event_schedule RPC).
class ScheduleSession {
  const ScheduleSession(this.raw, {required this.taken, required this.registered});

  /// The row as the website reads it (passed back unchanged where the app does not edit).
  final Map<String, dynamic> raw;
  final int taken;

  /// A competition with team registrations: its form is locked.
  final bool registered;

  String get id => raw['id'] as String;
  String get name => raw['name'] as String? ?? 'Session';
  String get kind => raw['kind'] as String? ?? 'other';
  String? get description => raw['description'] as String?;
  String? get venue => raw['venue'] as String?;
  DateTime get startsAt => DateTime.parse(raw['starts_at'] as String);
  DateTime get endsAt => DateTime.parse(raw['ends_at'] as String);
  int? get capacity => (raw['capacity'] as num?)?.toInt();
  bool get passAccess => raw['pass_access'] == true;
  String? get posterUrl => raw['poster_url'] as String?;
  bool get listed => raw['listed'] == true;
  String? get style => raw['style'] as String?;
  int get teamMin => (raw['team_min'] as num?)?.toInt() ?? 1;
  int get teamMax => (raw['team_max'] as num?)?.toInt() ?? 1;
  String get feeMode => raw['fee_mode'] as String? ?? 'per_team';
  int get feePaisa => (raw['fee_paisa'] as num?)?.toInt() ?? 0;
  int? get earlyFeePaisa => (raw['early_fee_paisa'] as num?)?.toInt();
  DateTime? get earlyUntil => raw['early_until'] is String ? DateTime.parse(raw['early_until'] as String) : null;
  bool get needsApproval => raw['needs_approval'] == true;
  DateTime? get registrationEndsAt =>
      raw['registration_ends_at'] is String ? DateTime.parse(raw['registration_ends_at'] as String) : null;
  bool get isCompetition => kind == 'competition';

  /// D-069: the form asked for every ticket holder of this session.
  List<FormFieldDef> get ticketFields {
    final form = raw['form'];
    final member = form is Map ? form['member'] : null;
    if (member is List && member.isNotEmpty) {
      return [for (final f in member) FormFieldDef.fromJson(Map<String, dynamic>.from(f as Map))];
    }
    return legacySessionFields(
      names: raw['attendee_names'] as String?,
      university: raw['attendee_university'] as String?,
      questions: raw['questions'],
    );
  }
}

class ScheduleData {
  const ScheduleData({required this.sessions, required this.tickets});
  final List<ScheduleSession> sessions;
  final List<EditorTicket> tickets;

  List<EditorTicket> get passes => tickets.where((t) => t.isPass).toList();

  /// D-087: tickets that open a session, and the one that opens only it (sessionTickets).
  ({EditorTicket? own, List<EditorTicket> all}) ticketsOf(String sessionId) {
    final all = tickets
        .where((t) => t.registrationFor == null && !t.allSessions && t.sessionIds.contains(sessionId))
        .toList();
    final own = all.length == 1 && all.first.sessionIds.length == 1 ? all.first : null;
    return (own: own, all: all);
  }

  /// Nobody can get in yet: no ticket of its own and not in a pass that exists.
  bool noWayIn(ScheduleSession s) =>
      !s.isCompetition && ticketsOf(s.id).all.isEmpty && !(s.passAccess && passes.isNotEmpty);
}

class EventSetupRepository {
  EventSetupRepository(this._db);
  final SupabaseClient _db;

  Future<EventForm> form(String eventId) async {
    final r = await Future.wait<Object?>([
      _db
          .from('events')
          .select(
            'id, slug, name, description, poster_url, venue, starts_at, ends_at, capacity, visibility, '
            'max_tickets_per_order, status, format, attendee_names, attendee_university, ticket_form',
          )
          .eq('id', eventId)
          .single(),
      _db
          .from('orders')
          .count()
          .eq('event_id', eventId)
          .inFilter('status', ['approved', 'under_review', 'awaiting_payment']),
    ]);
    final e = r[0]! as Map<String, dynamic>;
    return EventForm(
      id: e['id'] as String,
      slug: e['slug'] as String,
      name: e['name'] as String,
      format: e['format'] as String? ?? 'single',
      status: e['status'] as String,
      startsAt: DateTime.parse(e['starts_at'] as String),
      endsAt: DateTime.parse(e['ends_at'] as String),
      visibility: e['visibility'] as String? ?? 'public',
      description: e['description'] as String?,
      venue: e['venue'] as String?,
      posterUrl: e['poster_url'] as String?,
      capacity: (e['capacity'] as num?)?.toInt(),
      maxPerOrder: (e['max_tickets_per_order'] as num?)?.toInt(),
      ticketFields: ticketFieldsOf(
        e['ticket_form'],
        names: e['attendee_names'] as String?,
        university: e['attendee_university'] as String?,
      ),
      formLocked: (r[1]! as int) > 0,
    );
  }

  Future<List<EditorTicket>> tickets(String eventId) async {
    final r = await Future.wait<Object?>([
      _db.from('ticket_types').select().eq('event_id', eventId).order('sort_order').order('created_at'),
      _db.rpc<Object?>('event_availability', params: {'p_event_id': eventId}),
      _db
          .from('ticket_type_sessions')
          .select('ticket_type_id, session_id, event_sessions!inner ( event_id, name )')
          .eq('event_sessions.event_id', eventId),
      _db.from('event_sessions').select('id, name').eq('event_id', eventId),
    ]);
    final types = [for (final t in r[0]! as List) Map<String, dynamic>.from(t as Map)];
    final ids = [for (final t in types) t['id'] as String];
    var booked = <String>{};
    if (ids.isNotEmpty) {
      final b = await Future.wait([
        _db
            .from('order_items')
            .select('ticket_type_id, orders!inner ( status )')
            .inFilter('ticket_type_id', ids)
            .neq('orders.status', 'expired'),
        _db.from('tickets').select('ticket_type_id').inFilter('ticket_type_id', ids).eq('source', 'printed').limit(1000),
      ]);
      booked = {for (final list in b) for (final x in list) x['ticket_type_id'] as String};
    }
    final remaining = <String, int>{
      for (final a in (r[1] as List?) ?? const [])
        (a as Map)['ticket_type_id'] as String: (a['remaining'] as num?)?.toInt() ?? 0,
    };
    final access = [for (final a in r[2]! as List) a as Map];
    final sessionName = {for (final s in r[3]! as List) (s as Map)['id'] as String: s['name'] as String? ?? 'Session'};
    DateTime? at(Object? v) => v is String ? DateTime.parse(v) : null;
    return [
      for (final t in types)
        EditorTicket(
          id: t['id'] as String,
          name: t['name'] as String? ?? 'Ticket',
          description: t['description'] as String?,
          pricePaisa: (t['price_paisa'] as num?)?.toInt() ?? 0,
          quantity: (t['quantity'] as num?)?.toInt() ?? 0,
          saleStartsAt: at(t['sale_starts_at']),
          saleEndsAt: at(t['sale_ends_at']),
          requiresCard: t['requires_student_card'] == true,
          earlyPricePaisa: (t['early_price_paisa'] as num?)?.toInt(),
          earlyUntil: at(t['early_until']),
          allSessions: t['all_sessions'] == true,
          sessionIds: [
            for (final a in access)
              if (a['ticket_type_id'] == t['id']) a['session_id'] as String,
          ],
          booked: booked.contains(t['id']),
          taken: ((t['quantity'] as num?)?.toInt() ?? 0) - (remaining[t['id']] ?? ((t['quantity'] as num?)?.toInt() ?? 0)),
          registrationFor: t['registration_session_id'] == null
              ? null
              : (sessionName[t['registration_session_id']] ?? 'a competition'),
        ),
    ];
  }

  Future<List<EventAccount>> accounts(String orgId, String eventId) async {
    final r = await Future.wait([
      _db
          .from('payment_accounts')
          .select('id, kind, bank_name, account_title, account_number, iban')
          .eq('org_id', orgId)
          .eq('is_active', true)
          .order('created_at'),
      _db.from('event_payment_accounts').select('payment_account_id').eq('event_id', eventId),
    ]);
    final shown = {for (final x in r[1]) x['payment_account_id'] as String};
    return [
      for (final a in r[0]) (account: PaymentAccount.fromRow(a), shown: shown.contains(a['id'])),
    ];
  }

  Future<ScheduleData> schedule(String eventId) async {
    final r = await Future.wait<Object?>([
      _db.rpc<Object?>('event_schedule', params: {'p_event_id': eventId}),
      _db.rpc<Object?>('session_stats', params: {'p_event_id': eventId}),
      _db.from('team_registrations').select('session_id').eq('event_id', eventId).inFilter('status', ['pending', 'approved']),
      _db.from('event_sessions').select('id, style').eq('event_id', eventId),
      tickets(eventId),
    ]);
    final taken = {
      for (final s in (r[1] as List?) ?? const []) (s as Map)['session_id'] as String: (s['taken'] as num?)?.toInt() ?? 0,
    };
    final registered = {for (final x in r[2]! as List) (x as Map)['session_id'] as String};
    final styles = {for (final x in r[3]! as List) (x as Map)['id'] as String: x['style'] as String?};
    final sessions = [
      for (final s in (r[0] as List?) ?? const [])
        () {
          final raw = Map<String, dynamic>.from(s as Map);
          raw['style'] = styles[raw['id']];
          return ScheduleSession(raw, taken: taken[raw['id']] ?? 0, registered: registered.contains(raw['id']));
        }(),
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return ScheduleData(sessions: sessions, tickets: r[4]! as List<EditorTicket>);
  }
}

final eventSetupRepositoryProvider = Provider((ref) => EventSetupRepository(ref.watch(supabaseClientProvider)));

final eventFormProvider = FutureProvider.autoDispose.family<EventForm, String>(
  (ref, eventId) => ref.watch(eventSetupRepositoryProvider).form(eventId),
);

final editorTicketsProvider = FutureProvider.autoDispose.family<List<EditorTicket>, String>(
  (ref, eventId) => ref.watch(eventSetupRepositoryProvider).tickets(eventId),
);

final eventAccountsProvider = FutureProvider.autoDispose.family<List<EventAccount>, EventKey>((ref, k) async {
  final e = await ref.watch(orgEventProvider(k).future);
  return ref.watch(eventSetupRepositoryProvider).accounts(e.org.id, e.event.id);
});

final scheduleProvider = FutureProvider.autoDispose.family<ScheduleData, String>(
  (ref, eventId) => ref.watch(eventSetupRepositoryProvider).schedule(eventId),
);

/// The society's active payment accounts (new events show all of them).
final orgAccountsProvider = FutureProvider.autoDispose.family<List<PaymentAccount>, String>((ref, orgId) async {
  final rows = await ref
      .watch(supabaseClientProvider)
      .from('payment_accounts')
      .select('id, kind, bank_name, account_title, account_number, iban')
      .eq('org_id', orgId)
      .eq('is_active', true)
      .order('created_at');
  return [for (final a in rows) PaymentAccount.fromRow(a)];
});
