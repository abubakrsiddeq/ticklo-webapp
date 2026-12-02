import 'package:ticklo/core/utils/formatters.dart';

/// A promo or ambassador code the server accepted for this event (AMB-03/AMB-07).
/// The real discount is computed by Postgres when the order is made; this is
/// only what the app shows before booking.
class CodePreview {
  const CodePreview({
    required this.kind,
    required this.code,
    required this.name,
    required this.discountType,
    required this.discountValue,
    required this.minTickets,
  });

  /// promo or ambassador
  final String kind;
  final String code;
  final String? name;

  /// none, percent, or fixed (paisa off each ticket)
  final String discountType;
  final num discountValue;
  final int minTickets;

  /// "Remove code" from the code sheet.
  static const none = CodePreview(
    kind: 'promo',
    code: '',
    name: null,
    discountType: 'none',
    discountValue: 0,
    minTickets: 1,
  );

  /// e.g. "Promo code EARLY10 added: 10% off"
  String get label {
    final what = kind == 'ambassador' ? 'Code $code${name != null ? ' ($name)' : ''}' : 'Promo code $code';
    final off = switch (discountType) {
      'percent' => ': ${discountValue.toStringAsFixed(discountValue % 1 == 0 ? 0 : 1)}% off',
      'fixed' => ': ${formatPkr(discountValue.toInt())} off each ticket',
      _ => '',
    };
    final min = minTickets > 1 ? ' (with $minTickets or more tickets)' : '';
    return '$what added$off$min';
  }

  factory CodePreview.fromJson(Map<String, dynamic> json) => CodePreview(
    kind: json['kind'] as String? ?? 'promo',
    code: json['code'] as String? ?? '',
    name: json['name'] as String?,
    discountType: json['discountType'] as String? ?? 'none',
    discountValue: json['discountValue'] as num? ?? 0,
    minTickets: (json['minTickets'] as num?)?.toInt() ?? 1,
  );
}
