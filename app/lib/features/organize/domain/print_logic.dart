import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/features/organize/domain/ambassador_logic.dart';
import 'package:ticklo/features/organize/domain/report_logic.dart';

/// Paper (printed) tickets: batches, sellers and the money, the "hisaab"
/// (D-039, D-041). The numbers follow web/lib/print/sales.ts so the app, the
/// website's Sales & cash page and its CSV always agree.

/// Paper serials look like QWL-0042 (serialLabel on the website).
String serialLabel(String prefix, int n) => '$prefix-${n.toString().padLeft(4, '0')}';

/// "QWL-0012", "qwl-12", "12" → 12.
int? parseSerial(String? v) {
  final m = RegExp(r'(\d+)\s*$').firstMatch((v ?? '').trim());
  return m == null ? null : int.tryParse(m.group(1)!);
}

/// How a paper ticket was paid (SALE_METHODS on the website).
const saleMethods = <(String, String)>[
  ('cash', 'Cash'),
  ('jazzcash', 'JazzCash'),
  ('easypaisa', 'EasyPaisa'),
  ('bank', 'Bank transfer'),
  ('card', 'Card'),
  ('other', 'Other'),
];

String methodLabel(String? m) =>
    saleMethods.where((x) => x.$1 == m).firstOrNull?.$2 ?? (m == null || m.isEmpty ? 'Not recorded' : m);

/// One paper ticket as the sales numbers need it.
class SaleTicket {
  const SaleTicket({
    required this.serialNo,
    required this.prefix,
    required this.status,
    required this.typeName,
    required this.pricePaisa,
    this.batchId,
    this.ticketTypeId,
    this.saleStatus,
    this.saleSource,
    this.saleMethod,
    this.salePricePaisa,
    this.soldAt,
    this.sellerId,
  });

  final int serialNo;
  final String prefix;

  /// valid, checked_in or cancelled.
  final String status;
  final String typeName;
  final int pricePaisa;
  final String? batchId;
  final String? ticketTypeId;

  /// in_stock, sold, comp (free pass), returned or null.
  final String? saleStatus;

  /// marked (by a seller) or scan (found at the gate).
  final String? saleSource;
  final String? saleMethod;
  final int? salePricePaisa;
  final DateTime? soldAt;
  final String? sellerId;

  bool get sold => saleStatus == 'sold' || saleStatus == 'comp';
  bool get returned => saleStatus == 'returned';
  bool get voided => status == 'cancelled' && !returned;
  bool get used => status == 'checked_in';
  bool get inStock => !sold && !returned && status != 'cancelled';

  factory SaleTicket.fromRow(Map<String, dynamic> r) {
    final batch = r['print_batches'] as Map?;
    final type = r['ticket_types'] as Map?;
    return SaleTicket(
      serialNo: (r['serial_no'] as num?)?.toInt() ?? 0,
      prefix: batch?['prefix'] as String? ?? '',
      status: r['status'] as String? ?? 'valid',
      typeName: type?['name'] as String? ?? 'Ticket',
      pricePaisa: (type?['price_paisa'] as num?)?.toInt() ?? 0,
      batchId: r['batch_id'] as String?,
      ticketTypeId: r['ticket_type_id'] as String?,
      saleStatus: r['sale_status'] as String?,
      saleSource: r['sale_source'] as String?,
      saleMethod: r['sale_method'] as String?,
      salePricePaisa: (r['sale_price_paisa'] as num?)?.toInt(),
      soldAt: DateTime.tryParse(r['sold_at'] as String? ?? ''),
      sellerId: r['seller_id'] as String?,
    );
  }
}

/// Someone who sells paper tickets (print_sellers). Ambassadors are sellers too.
class SaleSeller {
  const SaleSeller({required this.id, required this.name, this.phone, this.userId, this.settledAt});
  final String id;
  final String name;
  final String? phone;
  final String? userId;
  final DateTime? settledAt;

  factory SaleSeller.fromRow(Map<String, dynamic> r) => SaleSeller(
    id: r['id'] as String,
    name: r['name'] as String? ?? 'Seller',
    phone: r['phone'] as String?,
    userId: r['user_id'] as String?,
    settledAt: DateTime.tryParse(r['settled_at'] as String? ?? ''),
  );
}

/// Money a seller (or the organizer desk) handed over. Minus corrects a mistake.
class CashEntry {
  const CashEntry({
    required this.id,
    required this.amountPaisa,
    required this.method,
    required this.createdAt,
    this.sellerId,
    this.note,
  });
  final String id;
  final String? sellerId;
  final int amountPaisa;
  final String method;
  final String? note;
  final DateTime createdAt;

  factory CashEntry.fromRow(Map<String, dynamic> r) => CashEntry(
    id: r['id'] as String,
    sellerId: r['seller_id'] as String?,
    amountPaisa: (r['amount_paisa'] as num?)?.toInt() ?? 0,
    method: r['method'] as String? ?? 'cash',
    note: r['note'] as String?,
    createdAt: DateTime.parse(r['created_at'] as String),
  );
}

typedef MethodTotal = ({String method, int count, int amount});

/// One seller's account (or the organizer's own tickets when [id] is null).
class SellerAccount {
  SellerAccount(this.id, this.name, [SaleSeller? s]) : phone = s?.phone, userId = s?.userId, settledAt = s?.settledAt;

  final String? id;
  final String name;
  final String? phone;
  final String? userId;
  final DateTime? settledAt;
  int given = 0;
  int inStock = 0;
  int sold = 0;
  int soldAtGate = 0;
  int comp = 0;
  int returned = 0;
  int voided = 0;

  /// Sold or free pass, scanned at the gate.
  int used = 0;

  /// Sold or free pass, not scanned.
  int noShow = 0;

  /// Paisa: sold × price.
  int expected = 0;

  /// Paisa received.
  int cash = 0;
  String ranges = '';
  bool changedAfterSettle = false;
  List<MethodTotal> byMethod = const [];

  /// Cash minus expected; below zero the seller still owes it.
  int get difference => cash - expected;
  bool get settled => settledAt != null;
  bool get isOrganizer => id == null;
}

typedef TypeSales = ({
  String name,
  int price,
  int printed,
  int sold,
  int comp,
  int returned,
  int inStock,
  int revenue,
});

class SalesSummary {
  const SalesSummary({
    required this.sellers,
    required this.totals,
    required this.byType,
    required this.printed,
    this.printingCost = 0,
  });

  /// The organizer's own account first when it has tickets or money.
  final List<SellerAccount> sellers;
  final SellerAccount totals;
  final List<TypeSales> byType;
  final int printed;

  /// Paisa, all batches together.
  final int printingCost;

  /// Money received minus printing cost.
  int get net => totals.cash - printingCost;

  int get outstanding => totals.expected - totals.cash > 0 ? totals.expected - totals.cash : 0;
}

/// [(QWL, 1), (QWL, 2), (QWL, 3), (QWL, 7)] → "QWL-0001 to 0003, QWL-0007".
String compressSerials(Iterable<({String prefix, int serialNo})> items) {
  final sorted = [...items]
    ..sort((a, b) {
      final c = a.prefix.compareTo(b.prefix);
      return c != 0 ? c : a.serialNo.compareTo(b.serialNo);
    });
  final parts = <String>[];
  ({String prefix, int serialNo})? start;
  ({String prefix, int serialNo})? prev;
  void flush() {
    final s = start, p = prev;
    if (s == null || p == null) return;
    parts.add(
      s.serialNo == p.serialNo
          ? serialLabel(s.prefix, s.serialNo)
          : '${serialLabel(s.prefix, s.serialNo)} to ${serialLabel(p.prefix, p.serialNo).split('-').last}',
    );
  }

  for (final it in sorted) {
    if (prev != null && it.prefix == prev.prefix && it.serialNo == prev.serialNo + 1) {
      prev = it;
      continue;
    }
    flush();
    start = it;
    prev = it;
  }
  flush();
  return parts.join(', ');
}

void _addTicket(SellerAccount b, SaleTicket t, Map<String, ({int count, int amount})> methods) {
  b.given++;
  if (t.returned) {
    b.returned++;
  } else if (t.sold) {
    if (t.saleStatus == 'sold') {
      b.sold++;
      if (t.saleSource == 'scan') b.soldAtGate++;
      final amount = t.salePricePaisa ?? t.pricePaisa;
      b.expected += amount;
      final key = t.saleMethod ?? 'unknown';
      final m = methods[key] ?? (count: 0, amount: 0);
      methods[key] = (count: m.count + 1, amount: m.amount + amount);
    } else {
      b.comp++;
    }
    if (t.used) {
      b.used++;
    } else {
      b.noShow++;
    }
    final settled = b.settledAt, soldAt = t.soldAt;
    if (settled != null && soldAt != null && soldAt.isAfter(settled)) b.changedAfterSettle = true;
  } else if (t.status == 'cancelled') {
    b.voided++;
  } else {
    b.inStock++;
  }
}

List<MethodTotal> _methodList(Map<String, ({int count, int amount})> m) =>
    [for (final e in m.entries) (method: e.key, count: e.value.count, amount: e.value.amount)]
      ..sort((a, b) => b.amount.compareTo(a.amount));

/// computeSalesSummary on the website.
SalesSummary computeSalesSummary(
  List<SaleTicket> tickets,
  List<SaleSeller> sellers,
  List<CashEntry> cash, {
  int printingCost = 0,
}) {
  final buckets = <String?, SellerAccount>{null: SellerAccount(null, 'Organizer (no seller)')};
  for (final s in sellers) {
    buckets[s.id] = SellerAccount(s.id, s.name, s);
  }
  final methodMaps = <String?, Map<String, ({int count, int amount})>>{};
  final ticketsOf = <String?, List<SaleTicket>>{};
  for (final t in tickets) {
    final key = t.sellerId != null && buckets.containsKey(t.sellerId) ? t.sellerId : null;
    _addTicket(buckets[key]!, t, methodMaps.putIfAbsent(key, () => {}));
    ticketsOf.putIfAbsent(key, () => []).add(t);
  }
  for (final e in cash) {
    final key = e.sellerId != null && buckets.containsKey(e.sellerId) ? e.sellerId : null;
    buckets[key]!.cash += e.amountPaisa;
  }
  for (final MapEntry(key: key, value: b) in buckets.entries) {
    b.ranges = compressSerials([
      for (final t in ticketsOf[key] ?? const <SaleTicket>[])
        if (!t.returned && t.status != 'cancelled') (prefix: t.prefix, serialNo: t.serialNo),
    ]);
    b.byMethod = _methodList(methodMaps[key] ?? const {});
  }

  final org = buckets[null]!;
  final list = [for (final b in buckets.values) if (b.id != null) b];
  final all = buckets.values.toList();
  int sum(int Function(SellerAccount b) f) => all.fold(0, (s, b) => s + f(b));
  final allMethods = <String, ({int count, int amount})>{};
  for (final m in methodMaps.values) {
    for (final e in m.entries) {
      final x = allMethods[e.key] ?? (count: 0, amount: 0);
      allMethods[e.key] = (count: x.count + e.value.count, amount: x.amount + e.value.amount);
    }
  }
  final totals = SellerAccount(null, 'Total')
    ..given = sum((b) => b.given)
    ..inStock = sum((b) => b.inStock)
    ..sold = sum((b) => b.sold)
    ..soldAtGate = sum((b) => b.soldAtGate)
    ..comp = sum((b) => b.comp)
    ..returned = sum((b) => b.returned)
    ..voided = sum((b) => b.voided)
    ..used = sum((b) => b.used)
    ..noShow = sum((b) => b.noShow)
    ..expected = sum((b) => b.expected)
    ..cash = sum((b) => b.cash)
    ..byMethod = _methodList(allMethods);

  final types = <String, TypeSales>{};
  for (final t in tickets) {
    final x =
        types[t.typeName] ??
        (name: t.typeName, price: t.pricePaisa, printed: 0, sold: 0, comp: 0, returned: 0, inStock: 0, revenue: 0);
    types[t.typeName] = (
      name: x.name,
      price: x.price,
      printed: x.printed + 1,
      sold: x.sold + (t.saleStatus == 'sold' ? 1 : 0),
      comp: x.comp + (t.saleStatus == 'comp' ? 1 : 0),
      returned: x.returned + (t.returned ? 1 : 0),
      inStock: x.inStock + (t.inStock ? 1 : 0),
      revenue: x.revenue + (t.saleStatus == 'sold' ? (t.salePricePaisa ?? t.pricePaisa) : 0),
    );
  }

  return SalesSummary(
    sellers: org.given > 0 || org.cash != 0 ? [org, ...list] : list,
    totals: totals,
    byType: types.values.toList(),
    printed: tickets.length,
    printingCost: printingCost,
  );
}

/// The website's Sales & cash CSV (print/sales/export): one row per seller,
/// the total, the money entries and the printing cost.
String paperSalesCsv(SalesSummary s, List<CashEntry> cash) {
  String rupees(int p) => (p / 100).toStringAsFixed(2);
  String when(DateTime d) => '${formatDate(d)}, ${formatTime(d)}';
  final names = {for (final b in s.sellers) b.id: b.name};
  final t = s.totals;
  List<Object?> line(String row, SellerAccount b, {bool total = false}) => [
    row,
    total ? '' : b.name,
    total ? '' : b.phone,
    total ? '' : b.ranges,
    b.given,
    b.returned,
    b.voided,
    b.comp,
    b.inStock,
    b.sold,
    b.soldAtGate,
    b.used,
    rupees(b.expected),
    rupees(b.cash),
    rupees(b.difference),
    b.settledAt == null ? '' : when(b.settledAt!),
  ];
  return toCsv(
    [
      'Row',
      'Seller',
      'Phone',
      'Serials now',
      'Given',
      'Returned',
      'Voided',
      'Free passes',
      'In stock',
      'Sold',
      'Sold found at gate',
      'Came in',
      'Should hand over (Rs)',
      'Received (Rs)',
      'Difference (Rs)',
      'Closed at',
    ],
    [
      for (final b in s.sellers) line('Seller', b),
      line('Total', t, total: true),
      [],
      ['Money received', 'When (PKT)', 'From', 'How', 'Amount (Rs)', 'Note'],
      for (final e in cash)
        ['Money', when(e.createdAt), names[e.sellerId] ?? 'Organizer', methodLabel(e.method), rupees(e.amountPaisa), e.note],
      [],
      ['Printing cost (Rs)', rupees(s.printingCost)],
    ],
  );
}

/// What a seller's WhatsApp message says: open the Sell screen (D-042).
Uri sellerWhatsApp({required String name, String? phone, required String eventName, required String sellUrl}) {
  final text =
      'Assalam o Alaikum $name! $eventName ke tickets bechne ke liye ye link kholein (TickLO par login karke): $sellUrl'
      '\n\nTicket ka QR scan karein, phir Cash / JazzCash / EasyPaisa, phir Sold.';
  return Uri.parse('https://wa.me/${whatsappNumber(phone)}?text=${Uri.encodeComponent(text)}');
}

/// A printed batch with its counts (getPrintOverview on the website).
class PrintBatch {
  const PrintBatch({
    required this.id,
    required this.prefix,
    required this.firstSerial,
    required this.quantity,
    required this.createdAt,
    required this.ticketTypeId,
    required this.typeName,
    required this.pricePaisa,
    this.label,
    this.downloadCount = 0,
    this.lastDownloadedAt,
    this.requireSale = false,
    this.printingCostPaisa = 0,
  });

  final String id;
  final String? label;
  final String prefix;
  final int firstSerial;
  final int quantity;
  final DateTime createdAt;
  final String ticketTypeId;
  final String typeName;
  final int pricePaisa;
  final int downloadCount;
  final DateTime? lastDownloadedAt;
  final bool requireSale;
  final int printingCostPaisa;

  static const select =
      'id, label, prefix, first_serial, quantity, created_at, download_count, last_downloaded_at, ticket_type_id, '
      'require_sale, printing_cost_paisa, ticket_types!inner ( name, price_paisa )';

  String get firstLabel => serialLabel(prefix, firstSerial);
  String get lastLabel => serialLabel(prefix, firstSerial + quantity - 1);

  /// "QWL-0001 to QWL-0100".
  String get range => '$firstLabel to $lastLabel';
  String get title => label?.trim().isNotEmpty == true ? label!.trim() : typeName;

  factory PrintBatch.fromRow(Map<String, dynamic> r) {
    final type = r['ticket_types'] as Map?;
    return PrintBatch(
      id: r['id'] as String,
      label: r['label'] as String?,
      prefix: r['prefix'] as String? ?? '',
      firstSerial: (r['first_serial'] as num?)?.toInt() ?? 1,
      quantity: (r['quantity'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(r['created_at'] as String),
      ticketTypeId: r['ticket_type_id'] as String,
      typeName: type?['name'] as String? ?? 'Ticket',
      pricePaisa: (type?['price_paisa'] as num?)?.toInt() ?? 0,
      downloadCount: (r['download_count'] as num?)?.toInt() ?? 0,
      lastDownloadedAt: DateTime.tryParse(r['last_downloaded_at'] as String? ?? ''),
      requireSale: r['require_sale'] == true,
      printingCostPaisa: (r['printing_cost_paisa'] as num?)?.toInt() ?? 0,
    );
  }
}

/// How a batch's tickets stand (sold includes free passes and used tickets).
class PaperCounts {
  const PaperCounts({
    this.printed = 0,
    this.inStock = 0,
    this.sold = 0,
    this.used = 0,
    this.returned = 0,
    this.voided = 0,
  });
  final int printed;
  final int inStock;
  final int sold;
  final int used;
  final int returned;
  final int voided;

  static PaperCounts of(Iterable<SaleTicket> tickets) {
    var printed = 0, inStock = 0, sold = 0, used = 0, returned = 0, voided = 0;
    for (final t in tickets) {
      printed++;
      if (t.inStock) inStock++;
      if (t.sold) sold++;
      if (t.used) used++;
      if (t.returned) returned++;
      if (t.voided) voided++;
    }
    return PaperCounts(
      printed: printed,
      inStock: inStock,
      sold: sold,
      used: used,
      returned: returned,
      voided: voided,
    );
  }
}

/// A ticket type that can be printed, with its paper numbers.
class PaperType {
  const PaperType({
    required this.id,
    required this.name,
    required this.pricePaisa,
    required this.quantity,
    required this.remaining,
    this.counts = const PaperCounts(),
    this.prefix,
  });
  final String id;
  final String name;
  final int pricePaisa;
  final int quantity;

  /// Places left to print or sell (event_availability).
  final int remaining;
  final PaperCounts counts;

  /// The serial prefix of its latest batch, e.g. QWL.
  final String? prefix;

  /// Active (selling), Ready (printed, nothing sold) or Not printed.
  String get stage => counts.printed == 0
      ? 'Not printed'
      : counts.sold > 0
      ? 'Active'
      : 'Ready';
}

/// Filters on a batch's tickets (design 101).
enum PaperFilter {
  all('All'),
  inStock('In stock'),
  sold('Sold'),
  used('Used'),
  returned('Returned'),
  voided('Voided');

  const PaperFilter(this.label);
  final String label;
}

/// One ticket of a batch with its buyer and check-in (getPrintBatch).
class PaperTicket {
  const PaperTicket({
    required this.id,
    required this.code,
    required this.serialNo,
    required this.serial,
    required this.status,
    this.buyer,
    this.phone,
    this.checkedInAt,
    this.checkedInBy,
    this.saleStatus,
    this.saleMethod,
    this.saleSource,
    this.seller,
  });

  final String id;
  final String code;
  final int serialNo;
  final String serial;
  final String status;
  final String? buyer;
  final String? phone;
  final DateTime? checkedInAt;
  final String? checkedInBy;
  final String? saleStatus;
  final String? saleMethod;
  final String? saleSource;
  final String? seller;

  static const select =
      'id, code, serial_no, status, holder_name, holder_phone, checked_in_at, checked_in_by, cancelled_at, '
      'sale_status, sale_method, sale_source, print_sellers ( name )';

  bool get sold => saleStatus == 'sold' || saleStatus == 'comp';
  bool get returned => saleStatus == 'returned';
  bool get voided => status == 'cancelled' && !returned;
  bool get used => status == 'checked_in';
  bool get inStock => !sold && !returned && status != 'cancelled';

  bool matches(PaperFilter f) => switch (f) {
    PaperFilter.all => true,
    PaperFilter.inStock => inStock,
    PaperFilter.sold => sold,
    PaperFilter.used => used,
    PaperFilter.returned => returned,
    PaperFilter.voided => voided,
  };

  /// "Sold · Cash", "Free pass", "Returned", "In stock" (as on the website).
  String get sale => switch (saleStatus) {
    'sold' => 'Sold · ${saleSource == 'scan' && saleMethod == null ? 'found at gate' : methodLabel(saleMethod)}',
    'comp' => 'Free pass',
    'returned' => 'Returned',
    _ => 'In stock',
  };

  /// The pill on the row.
  String get stateLabel => used
      ? 'Used'
      : returned
      ? 'Returned'
      : voided
      ? 'Voided'
      : saleStatus == 'comp'
      ? 'Free'
      : sold
      ? 'Sold'
      : 'In stock';

  factory PaperTicket.fromRow(Map<String, dynamic> r, String prefix, Map<String, String> names) {
    final no = (r['serial_no'] as num?)?.toInt() ?? 0;
    final holder = r['holder_name'] as String?;
    final by = r['checked_in_by'] as String?;
    return PaperTicket(
      id: r['id'] as String,
      code: r['code'] as String? ?? '',
      serialNo: no,
      serial: serialLabel(prefix, no),
      status: r['status'] as String? ?? 'valid',
      // The website writes "Printed ticket" until a buyer is known.
      buyer: holder == null || holder == 'Printed ticket' || holder.trim().isEmpty ? null : holder,
      phone: r['holder_phone'] as String?,
      checkedInAt: DateTime.tryParse(r['checked_in_at'] as String? ?? ''),
      checkedInBy: by == null ? null : (names[by] ?? 'Team member'),
      saleStatus: r['sale_status'] as String?,
      saleMethod: r['sale_method'] as String?,
      saleSource: r['sale_source'] as String?,
      seller: (r['print_sellers'] as Map?)?['name'] as String?,
    );
  }
}

/// The serial prefix rule of the website: 1 to 6 letters or digits.
bool isValidPrefix(String v) => RegExp(r'^[A-Z0-9]{1,6}$').hasMatch(v.trim().toUpperCase());

/// What the server allows for one batch.
const maxBatchQuantity = 2000;
