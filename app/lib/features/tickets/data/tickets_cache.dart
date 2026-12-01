import 'dart:convert';

import 'package:ticklo/core/security/secure_store.dart';
import 'package:ticklo/features/tickets/domain/my_tickets.dart';

/// The saved copy of My tickets (with QR tokens) so tickets open at a venue
/// without internet. Kept in the Keychain / Keystore, one copy per user, and
/// wiped on logout (key starts with [SecureStore.userDataPrefix]).
class TicketsCache {
  const TicketsCache();

  String _key(String userId) => '${SecureStore.userDataPrefix}tickets_$userId';

  Future<MyTickets?> read(String userId) async {
    try {
      final raw = await SecureStore.instance.read(key: _key(userId));
      if (raw == null) return null;
      return MyTickets.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on Object {
      // A broken or old copy is not worth crashing over: fetch again.
      return null;
    }
  }

  Future<void> write(String userId, MyTickets data) =>
      SecureStore.instance.write(key: _key(userId), value: jsonEncode(data.toJson()));
}
