import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/booking/domain/payment_account.dart';

// ORG-12 event report: the same sums as web/lib/queries/report.ts and the same
// CSV as web/app/org/[society]/events/[event]/report/export/route.ts.

/// One approved order of the report.
class ReportOrder {
  const ReportOrder({
    required this.id,
    required this.refCode,
    required this.buyerName,
    required this.buyerPhone,
    required this.totalPaisa,
    required this.ticketCount,
    required this.discountPaisa,
    required this.items,
    this.approvedAt,
    this.account,
    this.transactionId,
    this.promoCode,
    this.ambassador,
  });

  final String id;
  final String refCode;
  final String buyerName;
  final String buyerPhone;
  final int totalPaisa;
  final int ticketCount;
  final int discountPaisa;
  final DateTime? approvedAt;

  /// (ticket type name, quantity, unit price) per line.
  final List<({String name, int quantity, int unitPaisa})> items;

  /// The account of the approved payment proof.
  final PaymentAccount? account;
  final String? transactionId;
  final String? promoCode;

  /// "Saad (SAAD)" when an ambassador sold it.
  final String? ambassador;

  String get accountKey => account?.id ?? (totalPaisa == 0 ? 'free' : 'unknown');
  String get accountName => account != null
      ? '${account!.label} · ${account!.accountNumber}'
      : (totalPaisa == 0 ? 'Free tickets' : 'Not specified');

  factory ReportOrder.fromRow(Map<String, dynamic> o) {
    final proofs = [
      for (final p in (o['payment_proofs'] as List? ?? const []))
        if ((p as Map)['status'] == 'approved') p.cast<String, dynamic>(),
    ]..sort((a, b) => '${b['created_at']}'.compareTo('${a['created_at']}'));
    final proof = proofs.firstOrNull;
    final acc = proof?['payment_accounts'];
    final seller = o['print_sellers'];
    return ReportOrder(
      id: o['id'] as String,
      refCode: o['ref_code'] as String? ?? '',
      buyerName: o['buyer_name'] as String? ?? '',
      buyerPhone: o['buyer_phone'] as String? ?? '',
      totalPaisa: (o['total_paisa'] as num?)?.toInt() ?? 0,
      ticketCount: (o['ticket_count'] as num?)?.toInt() ?? 0,
      discountPaisa: (o['discount_paisa'] as num?)?.toInt() ?? 0,
      approvedAt: o['approved_at'] is String ? DateTime.parse(o['approved_at'] as String) : null,
      items: [
        for (final i in (o['order_items'] as List? ?? const []))
          (
            name: ((i as Map)['ticket_types'] as Map?)?['name'] as String? ?? 'Ticket',
            quantity: (i['quantity'] as num?)?.toInt() ?? 0,
            unitPaisa: (i['unit_price_paisa'] as num?)?.toInt() ?? 0,
          ),
      ],
      account: acc is Map ? PaymentAccount.fromRow(acc.cast<String, dynamic>()) : null,
      transactionId: proof?['transaction_id'] as String?,
      promoCode: (o['promo_codes'] as Map?)?['code'] as String?,
      ambassador: seller is Map ? '${seller['name']} (${seller['ref_code']})' : null,
    );
  }
}

/// [kind] is the account kind (bank, jazzcash …), 'free' or 'unknown'; null for ticket types.
typedef ReportLine = ({String name, String? kind, int count, int amountPaisa});

/// What the report adds to the live numbers of the event.
class ReportData {
  const ReportData({
    required this.orders,
    required this.totalPaisa,
    required this.tickets,
    required this.discountPaisa,
    required this.byAccount,
    required this.byType,
    required this.rejected,
    required this.printingCostPaisa,
    required this.ambassadorCount,
    required this.ambassadorTickets,
    required this.ambassadorRevenuePaisa,
    required this.rewardPaisa,
    required this.rewardDuePaisa,
    required this.promoOrders,
    required this.promoDiscountPaisa,
  });

  final List<ReportOrder> orders;

  /// Money from approved online orders.
  final int totalPaisa;
  final int tickets;

  /// D-043: byType shows list prices; discounts come off the total.
  final int discountPaisa;

  /// Per payment account, the largest first (count = orders).
  final List<ReportLine> byAccount;

  /// Per ticket type at list price (count = tickets).
  final List<ReportLine> byType;
  final int rejected;
  final int printingCostPaisa;
  final int ambassadorCount;
  final int ambassadorTickets;
  final int ambassadorRevenuePaisa;
  final int rewardPaisa;
  final int rewardDuePaisa;
  final int promoOrders;
  final int promoDiscountPaisa;

  int get freeOrders => orders.where((o) => o.totalPaisa == 0).length;

  factory ReportData.from(
    List<ReportOrder> orders, {
    int rejected = 0,
    int printingCostPaisa = 0,
    List<Map<String, dynamic>> ambassadors = const [],
  }) {
    final byAccount = <String, ReportLine>{};
    final byType = <String, ReportLine>{};
    var total = 0, tickets = 0, discount = 0, promoOrders = 0, promoDiscount = 0;
    for (final o in orders) {
      total += o.totalPaisa;
      discount += o.discountPaisa;
      tickets += o.ticketCount;
      if (o.promoCode != null) {
        promoOrders++;
        promoDiscount += o.discountPaisa;
      }
      final a = byAccount[o.accountKey];
      byAccount[o.accountKey] = (
        name: o.accountName,
        kind: o.account?.kind ?? (o.totalPaisa == 0 ? 'free' : 'unknown'),
        count: (a?.count ?? 0) + 1,
        amountPaisa: (a?.amountPaisa ?? 0) + o.totalPaisa,
      );
      for (final i in o.items) {
        final t = byType[i.name];
        byType[i.name] = (
          name: i.name,
          kind: null,
          count: (t?.count ?? 0) + i.quantity,
          amountPaisa: (t?.amountPaisa ?? 0) + i.quantity * i.unitPaisa,
        );
      }
    }
    int n(Map<String, dynamic> r, String k) => (r[k] as num?)?.toInt() ?? 0;
    final credited = ambassadors.where((r) => n(r, 'credited_tickets') > 0 || n(r, 'reward_paisa') > 0).toList();
    return ReportData(
      orders: orders,
      totalPaisa: total,
      tickets: tickets,
      discountPaisa: discount,
      byAccount: byAccount.values.toList()..sort((a, b) => b.amountPaisa.compareTo(a.amountPaisa)),
      byType: byType.values.toList(),
      rejected: rejected,
      printingCostPaisa: printingCostPaisa,
      ambassadorCount: credited.length,
      ambassadorTickets: credited.fold(0, (s, r) => s + n(r, 'credited_tickets')),
      ambassadorRevenuePaisa: credited.fold(0, (s, r) => s + n(r, 'credited_revenue_paisa')),
      rewardPaisa: credited.fold(0, (s, r) => s + n(r, 'reward_paisa')),
      rewardDuePaisa: credited.fold(0, (s, r) {
        final due = n(r, 'reward_paisa') - n(r, 'paid_paisa');
        return s + (due > 0 ? due : 0);
      }),
      promoOrders: promoOrders,
      promoDiscountPaisa: promoDiscount,
    );
  }
}

/// A CSV cell, safe for spreadsheets (toCsv: no formulas, quoted when needed).
String csvCell(Object? v) {
  var s = v == null ? '' : '$v';
  if (RegExp(r'^[=+\-@\t\r]').hasMatch(s)) s = "'$s";
  return RegExp(r'[",\n\r]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;
}

String toCsv(List<String> headers, List<List<Object?>> rows) =>
    '﻿${[headers, ...rows].map((r) => r.map(csvCell).join(',')).join('\r\n')}\r\n';

String _rupees(int paisa) => (paisa / 100).toStringAsFixed(2);

/// The report CSV, the same columns as the website's download.
String reportCsv(ReportData r) {
  final rows = <List<Object?>>[
    for (final o in r.orders)
      [
        o.refCode,
        o.buyerName,
        o.buyerPhone,
        o.items.map((i) => '${i.quantity}x ${i.name}').join('; '),
        o.ticketCount,
        _rupees(o.totalPaisa),
        _rupees(o.discountPaisa),
        o.promoCode ?? '',
        o.ambassador ?? '',
        o.accountName,
        o.transactionId,
        o.approvedAt == null ? '' : '${formatDate(o.approvedAt!)} ${formatTime(o.approvedAt!)}',
      ],
    [],
    ['TOTAL', '', '', '', r.tickets, _rupees(r.totalPaisa), _rupees(r.discountPaisa), '', '', '', '', ''],
    for (final a in r.byAccount)
      ['Account: ${a.name}', '', '', '${a.count} orders', '', _rupees(a.amountPaisa), '', '', '', '', '', ''],
  ];
  return toCsv(const [
    'Order',
    'Buyer',
    'Phone',
    'Tickets',
    'Ticket count',
    'Amount (PKR)',
    'Discount (PKR)',
    'Promo code',
    'Ambassador',
    'Paid to',
    'Transaction ID',
    'Approved at (PKT)',
  ], rows);
}
