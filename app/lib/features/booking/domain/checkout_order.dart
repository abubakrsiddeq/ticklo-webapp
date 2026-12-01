import 'package:ticklo/features/booking/domain/payment_account.dart';

class OrderLine {
  const OrderLine({required this.ticketTypeName, required this.quantity, required this.saleEndsAt});

  final String ticketTypeName;
  final int quantity;
  final DateTime? saleEndsAt;
}

/// The latest payment screenshot the student sent for this order.
class LastProof {
  const LastProof({required this.status, required this.rejectReason});

  /// pending, approved or rejected
  final String status;
  final String? rejectReason;
}

/// One of the student's orders, as the checkout and status screens show it
/// (same data as getOrderForBuyer on the website).
class CheckoutOrder {
  const CheckoutOrder({
    required this.id,
    required this.refCode,
    required this.status,
    required this.totalPaisa,
    required this.discountPaisa,
    required this.ticketCount,
    required this.holdExpiresAt,
    required this.requiresStudentCard,
    required this.rejectReason,
    required this.eventId,
    required this.eventName,
    required this.eventStatus,
    required this.eventStartsAt,
    required this.eventEndsAt,
    required this.societyName,
    required this.eventWebPath,
    required this.lines,
    required this.accounts,
    required this.proofCount,
    required this.lastProof,
  });

  final String id;

  /// e.g. "TL-048213": written in the transfer remarks.
  final String refCode;
  final String status;
  final int totalPaisa;
  final int discountPaisa;
  final int ticketCount;
  final DateTime? holdExpiresAt;
  final bool requiresStudentCard;
  final String? rejectReason;
  final String eventId;
  final String eventName;
  final String eventStatus;
  final DateTime eventStartsAt;
  final DateTime eventEndsAt;
  final String societyName;
  final String eventWebPath;
  final List<OrderLine> lines;
  final List<PaymentAccount> accounts;
  final int proofCount;
  final LastProof? lastProof;

  bool get isPaid => totalPaisa > 0;

  /// An unpaid hold that ran out is "expired" before the cron job marks it.
  String effectiveStatus(DateTime now) {
    if (status == 'awaiting_payment' && holdExpiresAt != null && !holdExpiresAt!.isAfter(now)) return 'expired';
    return status;
  }

  /// PAY-08: a rejected order can get a new screenshot while the sale is open
  /// (web: canRetry).
  bool canRetry(DateTime now) {
    if (status != 'rejected' || eventStatus != 'published') return false;
    return lines.every((l) => now.isBefore(l.saleEndsAt ?? eventStartsAt));
  }

  /// Upload form is shown: waiting for payment, or rejected and allowed to retry.
  bool canUpload(DateTime now) {
    final s = effectiveStatus(now);
    return s == 'awaiting_payment' || (s == 'rejected' && canRetry(now));
  }

  /// D-064: an unpaid booking without any screenshot can be cancelled.
  bool canCancel(DateTime now) => effectiveStatus(now) == 'awaiting_payment' && proofCount == 0;

  String get itemsSummary => lines.map((l) => '${l.quantity}× ${l.ticketTypeName}').join(', ');
}
