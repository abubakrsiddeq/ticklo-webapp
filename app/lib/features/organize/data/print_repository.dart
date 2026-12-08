import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/domain/org.dart';
import 'package:ticklo/features/organize/domain/org_event.dart';
import 'package:ticklo/features/organize/domain/print_logic.dart';

/// Everything the paper ticket screens show for one event: the website's
/// Paper tickets page (getPrintOverview) and Sales & cash page
/// (getPrintSales) in one read.
class PaperData {
  const PaperData({
    required this.org,
    required this.event,
    required this.batches,
    required this.batchCounts,
    required this.types,
    required this.summary,
    required this.sellers,
    required this.cash,
    required this.team,
    required this.nextSerial,
    this.sharedPrintStock = false,
    this.now,
  });

  final Org org;
  final OrgEvent event;

  /// Newest first.
  final List<PrintBatch> batches;
  final Map<String, PaperCounts> batchCounts;
  final List<PaperType> types;
  final SalesSummary summary;
  final List<SaleSeller> sellers;
  final List<CashEntry> cash;
  final List<TeamPerson> team;

  /// The next serial number of the event (batches continue the numbering).
  final int nextSerial;
  final bool sharedPrintStock;
  final DateTime? now;

  /// A cancelled event is read only (as on the website).
  bool get editable => event.status != 'cancelled';
  bool get ended => !event.endsAt.isAfter(now ?? DateTime.now());

  /// New batches only for a published event that has not ended.
  String? get createBlock => event.status == 'cancelled'
      ? 'This event is cancelled.'
      : event.status != 'published'
      ? 'Paper tickets can be made once TickLO has approved the event.'
      : ended
      ? 'This event has ended.'
      : null;
  bool get canCreate => createBlock == null;

  PaperCounts countsOf(String batchId) => batchCounts[batchId] ?? const PaperCounts();
  int get canStillPrint => types.fold(0, (s, t) => s + t.remaining);

  /// The batch number shown to people: Batch 1 is the oldest.
  int numberOf(PrintBatch b) => batches.length - batches.indexOf(b);

  String sellerName(String? id) => id == null
      ? 'Organizer'
      : sellers.where((s) => s.id == id).firstOrNull?.name ?? 'Seller';
  bool sellerSettled(String? id) => id != null && sellers.any((s) => s.id == id && s.settledAt != null);

  /// For the serial hint ("e.g. QWL-0001"): the first batch's prefix.
  String get examplePrefix => batches.isEmpty ? 'QWL' : batches.last.prefix;

  /// The Sell screen sellers open (website address, also opens the app).
  Uri get sellUrl => Env.site('/sell/${event.id}');

  /// The latest batch of a ticket type, whose design a new batch can reuse.
  PrintBatch? latestBatchOf(String ticketTypeId) => batches.where((b) => b.ticketTypeId == ticketTypeId).firstOrNull;
}

/// One batch with its tickets (getPrintBatch on the website).
class PaperBatchData {
  const PaperBatchData({required this.org, required this.event, required this.batch, required this.tickets});
  final Org org;
  final OrgEvent event;
  final PrintBatch batch;
  final List<PaperTicket> tickets;

  bool get editable => event.status != 'cancelled';
  int count(PaperFilter f) => tickets.where((t) => t.matches(f)).length;
  int get printable => tickets.where((t) => t.status != 'cancelled').length;
}

class PrintRepository {
  PrintRepository(this._db);
  final SupabaseClient _db;

  static const _page = 1000; // PostgREST sends at most 1000 rows at a time

  static List<Map<String, dynamic>> _rows(Object? x) => [
    for (final e in (x as List? ?? const [])) (e as Map).cast<String, dynamic>(),
  ];

  Future<List<Map<String, dynamic>>> _paged(PostgrestTransformBuilder<List<Map<String, dynamic>>> Function(int from, int to) q) async {
    final all = <Map<String, dynamic>>[];
    for (var from = 0; ; from += _page) {
      final chunk = await q(from, from + _page - 1);
      all.addAll(chunk);
      if (chunk.length < _page || all.length >= 20000) break;
    }
    return all;
  }

  Future<PaperData> load(Org org, OrgEvent event) async {
    final id = event.id;
    final r = await Future.wait<Object?>([
      _db.from('print_batches').select(PrintBatch.select).eq('event_id', id).order('created_at', ascending: false),
      _paged(
        (from, to) => _db
            .from('tickets')
            .select(
              'batch_id, ticket_type_id, serial_no, status, sale_status, sale_source, sale_method, sale_price_paisa, '
              'sold_at, seller_id, print_batches!inner ( prefix ), ticket_types!inner ( name, price_paisa )',
            )
            .eq('event_id', id)
            .eq('source', 'printed')
            .order('serial_no')
            .range(from, to),
      ),
      // D-044: competition entry fees are registered online by teams, never printed.
      _db
          .from('ticket_types')
          .select('id, name, price_paisa, quantity, sort_order')
          .eq('event_id', id)
          .isFilter('registration_session_id', null)
          .order('sort_order'),
      _db.rpc<Object?>('event_availability', params: {'p_event_id': id}),
      _db
          .from('print_sellers')
          .select('id, name, phone, user_id, settled_at, created_at')
          .eq('event_id', id)
          .order('created_at'),
      _db
          .from('print_cash_entries')
          .select('id, seller_id, amount_paisa, method, note, created_at')
          .eq('event_id', id)
          .order('created_at', ascending: false),
      _db.rpc<Object?>('org_team', params: {'p_org_id': org.id}),
      _db
          .from('tickets')
          .select('serial_no')
          .eq('event_id', id)
          .not('serial_no', 'is', null)
          .order('serial_no', ascending: false)
          .limit(1)
          .maybeSingle(),
      _db.from('events').select('shared_print_stock').eq('id', id).single(),
    ]);

    final batches = [for (final b in _rows(r[0])) PrintBatch.fromRow(b)];
    final tickets = [for (final t in _rows(r[1])) SaleTicket.fromRow(t)];
    final remaining = {
      for (final a in _rows(r[3])) a['ticket_type_id'] as String: (a['remaining'] as num?)?.toInt() ?? 0,
    };
    final sellers = [for (final s in _rows(r[4])) SaleSeller.fromRow(s)];
    final cash = [for (final c in _rows(r[5])) CashEntry.fromRow(c)];
    final printingCost = batches.fold(0, (s, b) => s + b.printingCostPaisa);

    final byBatch = <String, List<SaleTicket>>{};
    final byType = <String, List<SaleTicket>>{};
    for (final t in tickets) {
      if (t.batchId != null) byBatch.putIfAbsent(t.batchId!, () => []).add(t);
      if (t.ticketTypeId != null) byType.putIfAbsent(t.ticketTypeId!, () => []).add(t);
    }
    final last = (r[7] as Map?)?['serial_no'] as num?;

    return PaperData(
      org: org,
      event: event,
      batches: batches,
      batchCounts: {for (final e in byBatch.entries) e.key: PaperCounts.of(e.value)},
      types: [
        for (final t in _rows(r[2]))
          PaperType(
            id: t['id'] as String,
            name: t['name'] as String? ?? 'Ticket',
            pricePaisa: (t['price_paisa'] as num?)?.toInt() ?? 0,
            quantity: (t['quantity'] as num?)?.toInt() ?? 0,
            remaining: remaining[t['id']] ?? 0,
            counts: PaperCounts.of(byType[t['id']] ?? const []),
            prefix: batches.where((b) => b.ticketTypeId == t['id']).firstOrNull?.prefix,
          ),
      ],
      summary: computeSalesSummary(tickets, sellers, cash, printingCost: printingCost),
      sellers: sellers,
      cash: cash,
      team: [for (final p in _rows(r[6])) TeamPerson.fromRow(p)],
      nextSerial: (last?.toInt() ?? 0) + 1,
      sharedPrintStock: (r[8] as Map)['shared_print_stock'] as bool,
    );
  }

  Future<PaperBatchData?> batch(Org org, OrgEvent event, String batchId) async {
    final r = await Future.wait<Object?>([
      _db.from('print_batches').select(PrintBatch.select).eq('id', batchId).eq('event_id', event.id).maybeSingle(),
      _paged(
        (from, to) =>
            _db.from('tickets').select(PaperTicket.select).eq('batch_id', batchId).order('serial_no').range(from, to),
      ),
    ]);
    final row = r[0] as Map<String, dynamic>?;
    if (row == null) return null;
    final batch = PrintBatch.fromRow(row);
    final rows = _rows(r[1]);
    final scannerIds = {
      for (final t in rows)
        if (t['checked_in_by'] != null) t['checked_in_by'] as String,
    };
    final names = <String, String>{};
    if (scannerIds.isNotEmpty) {
      try {
        final people = await _db.from('profiles').select('id, full_name').inFilter('id', scannerIds.toList());
        for (final p in people) {
          names[p['id'] as String] = (p['full_name'] as String?) ?? 'Team member';
        }
      } on Object {
        // Names are a nice-to-have; the list still works.
      }
    }
    return PaperBatchData(
      org: org,
      event: event,
      batch: batch,
      tickets: [for (final t in rows) PaperTicket.fromRow(t, batch.prefix, names)],
    );
  }

  /// A batch's saved design (plain JSON), for a new batch with the same look.
  Future<Object?> designOf(String batchId) async {
    final row = await _db.from('print_batches').select('design').eq('id', batchId).maybeSingle();
    return row?['design'];
  }
}

final printRepositoryProvider = Provider((ref) => PrintRepository(ref.watch(supabaseClientProvider)));

final paperDataProvider = FutureProvider.autoDispose.family<PaperData, EventKey>((ref, k) async {
  final e = await ref.watch(orgEventProvider(k).future);
  return ref.watch(printRepositoryProvider).load(e.org, e.event);
});

typedef BatchKey = ({String society, String event, String batch});

final paperBatchProvider = FutureProvider.autoDispose.family<PaperBatchData?, BatchKey>((ref, k) async {
  final e = await ref.watch(orgEventProvider((society: k.society, event: k.event)).future);
  return ref.watch(printRepositoryProvider).batch(e.org, e.event, k.batch);
});
