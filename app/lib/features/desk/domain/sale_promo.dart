import 'package:ticklo/core/utils/formatters.dart';

/// An active promo code that can be used for a scanned paper ticket.
class SalePromo {
  const SalePromo({
    required this.id,
    required this.code,
    required this.discountType,
    required this.discountValue,
    this.note,
  });

  final String id;
  final String code;
  final String discountType;
  final int discountValue;
  final String? note;

  String get discountLabel =>
      discountType == 'percent' ? '$discountValue% off' : '${formatPkr(discountValue)} off per ticket';

  factory SalePromo.fromJson(Map<String, dynamic> json) => SalePromo(
    id: json['id'] as String,
    code: json['code'] as String,
    discountType: json['discount_type'] as String,
    discountValue: (json['discount_value'] as num).toInt(),
    note: json['note'] as String?,
  );
}
