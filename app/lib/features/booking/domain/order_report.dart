/// A "my payment is not approved" report (ADM-04 dispute) on an order.
class OrderReport {
  const OrderReport({required this.status, required this.message, required this.adminNote, required this.createdAt});

  /// open or resolved
  final String status;
  final String message;
  final String? adminNote;
  final DateTime createdAt;

  bool get isOpen => status == 'open';

  factory OrderReport.fromRow(Map<String, dynamic> row) => OrderReport(
    status: row['status'] as String,
    message: row['message'] as String? ?? '',
    adminNote: row['admin_note'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
  );
}
