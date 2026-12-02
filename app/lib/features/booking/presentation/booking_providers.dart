import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/booking/data/booking_repository.dart';
import 'package:ticklo/features/booking/domain/booking_event.dart';
import 'package:ticklo/features/booking/domain/checkout_order.dart';
import 'package:ticklo/features/booking/domain/order_report.dart';

/// The event with its ticket types and form, for the booking screen.
final bookingEventProvider = FutureProvider.autoDispose.family<BookingEvent?, String>((ref, eventId) {
  return ref.watch(bookingRepositoryProvider).loadEvent(eventId);
});

/// The logged-in student's name and phone (asked when missing).
final buyerProfileProvider = FutureProvider.autoDispose<BuyerProfile?>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(bookingRepositoryProvider).loadProfile(userId);
});

/// One of the student's own orders, for the checkout / status screen.
final checkoutOrderProvider = FutureProvider.autoDispose.family<CheckoutOrder?, String>((ref, orderId) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return null;
  return ref.watch(bookingRepositoryProvider).loadOrder(orderId, userId);
});

/// My reports (disputes) on one order.
final orderReportsProvider = FutureProvider.autoDispose.family<List<OrderReport>, String>((ref, orderId) {
  return ref.watch(bookingRepositoryProvider).reports(orderId);
});
