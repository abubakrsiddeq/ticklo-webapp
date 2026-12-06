/// A paper ticket given to me to sell (my_print_stock, SAL-01).
class StockTicket {
  const StockTicket({
    required this.serial,
    required this.serialNo,
    required this.ticketType,
    required this.pricePaisa,
    required this.saleStatus,
    required this.method,
    required this.soldAt,
    this.salePricePaisa,
    this.saleDiscountPaisa = 0,
    this.promoCode,
  });

  final String serial;
  final int serialNo;
  final String ticketType;
  final int pricePaisa;

  /// in_stock, sold, comp (free pass) or returned.
  final String saleStatus;
  final String? method;
  final DateTime? soldAt;
  final int? salePricePaisa;
  final int saleDiscountPaisa;
  final String? promoCode;

  int get amountPaisa => salePricePaisa ?? pricePaisa;

  bool get sold => saleStatus == 'sold' || saleStatus == 'comp';

  factory StockTicket.fromRow(Map<String, dynamic> r) => StockTicket(
    serial: r['serial'] as String? ?? '',
    serialNo: (r['serial_no'] as num?)?.toInt() ?? 0,
    ticketType: r['ticket_type'] as String? ?? '',
    pricePaisa: (r['price_paisa'] as num?)?.toInt() ?? 0,
    saleStatus: r['sale_status'] as String? ?? 'in_stock',
    method: r['sale_method'] as String?,
    soldAt: r['sold_at'] is String ? DateTime.parse(r['sold_at'] as String) : null,
    salePricePaisa: (r['sale_price_paisa'] as num?)?.toInt(),
    saleDiscountPaisa: (r['sale_discount_paisa'] as num?)?.toInt() ?? 0,
    promoCode: r['promo_code'] as String?,
  );
}

/// What came back from selling one ticket (web: SellResult).
class SellOutcome {
  const SellOutcome({required this.result, this.serial, this.ticketType, this.pricePaisa, this.discountPaisa, this.promoCode, this.comp = false});
  final String result;
  final String? serial;
  final String? ticketType;
  final int? pricePaisa;
  final int? discountPaisa;
  final String? promoCode;
  final bool comp;

  bool get ok => result == 'ok';

  /// Same words as the website's Sell screen.
  String get title => switch (result) {
    'ok' => comp ? 'Free pass given' : 'Sold',
    'already_sold' => 'Already sold',
    'not_yours' => 'Not your ticket',
    'returned' => 'Returned ticket',
    'voided' => 'Voided ticket',
    'not_found' || 'invalid' => 'Not a paper ticket',
    'not_allowed' => 'Not allowed',
    _ => 'Could not sell',
  };

  String get body => switch (result) {
    'ok' => 'Give the ticket. Entry is at the gate.',
    'already_sold' => 'This ticket was sold before. Do not sell it again.',
    'not_yours' => 'This ticket belongs to another seller.',
    'returned' => 'This ticket was returned unsold and cannot be sold.',
    'voided' => 'This ticket was voided (lost or stolen).',
    'not_allowed' => 'You cannot sell tickets for this event.',
    _ => 'Scan the QR on a TickLO paper ticket.',
  };

  factory SellOutcome.fromJson(Map<String, dynamic> j) => SellOutcome(
    result: j['result'] as String? ?? 'invalid',
    serial: j['serial'] as String?,
    ticketType: j['ticket_type'] as String?,
    pricePaisa: (j['price_paisa'] as num?)?.toInt(),
    discountPaisa: (j['discount_paisa'] as num?)?.toInt(),
    promoCode: j['promo_code'] as String?,
    comp: j['comp'] == true,
  );
}
