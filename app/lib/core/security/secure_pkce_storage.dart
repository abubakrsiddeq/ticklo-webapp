import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/security/secure_store.dart';

/// Keeps the one-time PKCE code verifier (used by email links and sign-in
/// flows) in the Keychain / Keystore too, instead of SharedPreferences.
class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage();

  static const _prefix = 'ticklo_pkce_';

  @override
  Future<String?> getItem({required String key}) => SecureStore.instance.read(key: '$_prefix$key');

  @override
  Future<void> setItem({required String key, required String value}) =>
      SecureStore.instance.write(key: '$_prefix$key', value: value);

  @override
  Future<void> removeItem({required String key}) => SecureStore.instance.delete(key: '$_prefix$key');
}
