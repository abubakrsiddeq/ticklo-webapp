import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/security/secure_store.dart';

/// Keeps the Supabase login session (access + refresh token) in the
/// Keychain / Keystore instead of Supabase's default SharedPreferences,
/// which is a plain file on the phone.
class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();

  static const _key = supabasePersistSessionKey;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => SecureStore.instance.containsKey(key: _key);

  @override
  Future<String?> accessToken() => SecureStore.instance.read(key: _key);

  @override
  Future<void> removePersistedSession() => SecureStore.instance.delete(key: _key);

  @override
  Future<void> persistSession(String persistSessionString) =>
      SecureStore.instance.write(key: _key, value: persistSessionString);
}
