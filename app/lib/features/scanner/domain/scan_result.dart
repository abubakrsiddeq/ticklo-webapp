/// What the server answered for one scan (scan-verify / scan-session /
/// manual check-in). Same fields as ScanResponse in web/lib/scan/results.ts.
class ScanResult {
  const ScanResult({
    required this.result,
    this.holderName,
    this.ticketType,
    this.requiresStudentCard = false,
    this.checkedInAt,
    this.serial,
    this.returned = false,
    this.ticketId,
    this.gateSold = false,
    this.salePricePaisa,
    this.session,
  });

  /// ok, already_used, expired_code, wrong_event, invalid, not_found,
  /// cancelled, not_allowed, not_sold or wrong_session.
  final String result;
  final String? holderName;
  final String? ticketType;
  final bool requiresStudentCard;
  final DateTime? checkedInAt;

  /// Printed (paper) ticket serial, e.g. "A-0042" (PRT-09).
  final String? serial;

  /// Paper ticket given back unsold (D-041).
  final bool returned;
  final String? ticketId;

  /// This scan counted an unsold paper ticket as sold at the gate (D-042).
  final bool gateSold;
  final int? salePricePaisa;

  /// Festival session name (D-044).
  final String? session;

  bool get isOk => result == 'ok';

  factory ScanResult.fromJson(Map<String, dynamic> json) {
    final at = json['checked_in_at'];
    return ScanResult(
      result: json['result'] as String? ?? 'invalid',
      holderName: json['holder_name'] as String?,
      ticketType: json['ticket_type'] as String?,
      requiresStudentCard: json['requires_student_card'] == true,
      checkedInAt: at is String ? DateTime.tryParse(at) : null,
      serial: json['serial'] as String?,
      returned: json['returned'] == true,
      ticketId: json['ticket_id'] as String?,
      gateSold: json['gate_sold'] == true,
      salePricePaisa: (json['sale_price_paisa'] as num?)?.toInt(),
      session: json['session'] as String?,
    );
  }
}
