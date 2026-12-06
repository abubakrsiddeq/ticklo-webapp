import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ticklo/core/api/app_api.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/desk/domain/sale_promo.dart';
import 'package:ticklo/features/desk/domain/sell_event.dart';
import 'package:ticklo/features/desk/domain/stock_ticket.dart';

class DeskFailure implements Exception {
  DeskFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Selling paper tickets at the desk (SAL-03, D-111). A scanned QR goes to the
/// website's /api/app/sell route, which checks the signature; the app never can.
class DeskRepository {
  DeskRepository(this._db, this._api);
  final SupabaseClient _db;
  final AppApi _api;

  Future<List<SellEvent>> events() async {
    final rows = await _db.rpc<List<dynamic>>('my_sell_events');
    return rows.cast<Map<String, dynamic>>().map(SellEvent.fromRow).toList();
  }

  Future<List<StockTicket>> stock(String eventId) async {
    final rows = await _db.rpc<List<dynamic>>('my_print_stock', params: {'p_event_id': eventId});
    return rows.cast<Map<String, dynamic>>().map(StockTicket.fromRow).toList()
      ..sort((a, b) => a.serialNo.compareTo(b.serialNo));
  }

  Future<List<SalePromo>> promosForQr({required String eventId, required String token}) async {
    try {
      final res = await _api.postJson('/sell/promos', {'event_id': eventId, 'token': token});
      if (!res.ok) throw DeskFailure(res.error ?? 'Could not load promo codes.');
      final rows = res.data;
      if (rows is! List) throw DeskFailure('Could not load promo codes.');
      return rows.whereType<Map<String, dynamic>>().map(SalePromo.fromJson).toList();
    } on ApiFailure catch (e) {
      throw DeskFailure(
        e.kind == ApiFailureKind.websiteOutdated
            ? 'Promo selection needs a TickLO website update. Use the TickLO website.'
            : e.message,
      );
    }
  }

  Future<SellOutcome> sellByQr({
    required String token,
    required String method,
    required bool comp,
    String? promoId,
    String? buyerName,
    String? buyerPhone,
  }) async {
    try {
      final res = await _api.postJson('/sell', {
        'token': token,
        'method': method,
        'comp': comp,
        'promo_id': promoId,
        'buyer_name': buyerName,
        'buyer_phone': buyerPhone,
      });
      if (!res.ok) throw DeskFailure(res.error ?? 'Could not sell. Try again.');
      return SellOutcome.fromJson(res.data as Map<String, dynamic>? ?? const {});
    } on ApiFailure catch (e) {
      throw DeskFailure(
        e.kind == ApiFailureKind.websiteOutdated
            ? 'Selling in the app is not ready yet. Use the TickLO website.'
            : e.message,
      );
    }
  }

  /// QR damaged: mark one serial (or a range) sold. Returns how many changed.
  Future<int> sellBySerial({
    required String eventId,
    required int from,
    int? to,
    required String method,
    required bool comp,
  }) async {
    try {
      final n = await _db.rpc<Object?>(
        'mark_printed_sold',
        params: {
          'p_event_id': eventId,
          'p_from': from,
          'p_to': to ?? from,
          'p_method': method,
          'p_comp': comp,
          'p_buyer_name': null,
          'p_buyer_phone': null,
        },
      );
      return (n as num?)?.toInt() ?? 0;
    } on PostgrestException catch (e) {
      final d = e.details;
      throw DeskFailure(d is String && d.isNotEmpty ? d : 'Could not mark it sold.');
    }
  }

  /// Organizers only (print_staff_event): put a sold ticket back in stock.
  Future<void> undo({required String eventId, required int serialNo}) async {
    try {
      await _db.rpc<Object?>(
        'undo_printed_sale',
        params: {'p_event_id': eventId, 'p_from': serialNo, 'p_to': serialNo},
      );
    } on PostgrestException catch (e) {
      final d = e.details;
      throw DeskFailure(d is String && d.isNotEmpty ? d : 'Could not undo this sale.');
    }
  }
}

/// "QWL-0042" -> 42 (web: parseSerial).
int? parseSerial(String v) {
  final m = RegExp(r'(\d{1,6})\s*$').firstMatch(v.trim());
  return m == null ? null : int.parse(m.group(1)!);
}

final deskRepositoryProvider = Provider(
  (ref) => DeskRepository(ref.watch(supabaseClientProvider), ref.watch(appApiProvider)),
);

final sellEventsProvider = FutureProvider.autoDispose<List<SellEvent>>((ref) async {
  if (ref.watch(currentUserProvider.select((u) => u?.id)) == null) return const [];
  return ref.watch(deskRepositoryProvider).events();
});

final stockProvider = FutureProvider.autoDispose.family<List<StockTicket>, String>((ref, eventId) {
  return ref.watch(deskRepositoryProvider).stock(eventId);
});
