import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/scanner/data/scanner_repository.dart';
import 'package:ticklo/features/scanner/domain/scan_doors.dart';
import 'package:ticklo/features/scanner/domain/scan_event.dart';

/// Events this person can scan at now. Empty when logged out.
final scanEventsProvider = FutureProvider.autoDispose<List<ScanEvent>>((ref) async {
  final userId = ref.watch(currentUserProvider.select((u) => u?.id));
  if (userId == null) return const [];
  return ref.watch(scannerRepositoryProvider).myScanEvents();
});

/// One event from [scanEventsProvider], or null if this person can't scan it.
final scanEventProvider = FutureProvider.autoDispose.family<ScanEvent?, String>((ref, eventId) async {
  final events = await ref.watch(scanEventsProvider.future);
  for (final e in events) {
    if (e.id == eventId) return e;
  }
  return null;
});

/// The doors (main gate, sessions) this person may scan at for one event.
final scanDoorsProvider = FutureProvider.autoDispose.family<ScanDoors, String>((ref, eventId) {
  return ref.watch(scannerRepositoryProvider).doors(eventId);
});

/// The event has paper tickets, so the gate can sell them too (D-042).
final eventHasPrintedProvider = FutureProvider.autoDispose.family<bool, String>((ref, eventId) {
  return ref.watch(scannerRepositoryProvider).hasPrinted(eventId);
});
