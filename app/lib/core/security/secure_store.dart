import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The only place the app keeps secrets (login session, later offline
/// tickets): iOS Keychain and Android Keystore, never plain files or
/// SharedPreferences. See SECURITY.md.
abstract final class SecureStore {
  static const instance = FlutterSecureStorage(
    // Readable after the first unlock (so background refresh works), never
    // synced to iCloud Keychain or restored onto another device.
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
    // Data that cannot be decrypted (e.g. after a restore) is wiped, not crashed on.
    aOptions: AndroidOptions(),
  );

  static const _installedFlag = 'ticklo_installed';

  /// iOS keeps Keychain items after the app is deleted. On the first start
  /// after a (re)install, clear them so an old login never comes back.
  /// SharedPreferences is deleted with the app, so its flag marks a fresh install.
  static Future<void> wipeOnFreshInstall() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_installedFlag) == true) return;
    await instance.deleteAll();
    await prefs.setBool(_installedFlag, true);
  }
}
