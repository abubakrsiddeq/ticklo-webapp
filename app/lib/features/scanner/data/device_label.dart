import 'dart:io';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// SCN-10 "kaunsa device": a short label saved with every check-in so
/// organizers can see which phone let someone in, e.g. "Android app #k3x9qa".
/// The random id is not personal data and not secret.
abstract final class DeviceLabel {
  static const _key = 'ticklo_device_id';
  static String? _cached;

  static Future<String> get() async {
    if (_cached != null) return _cached!;
    final os = Platform.isIOS ? 'iOS' : (Platform.isAndroid ? 'Android' : 'Other');
    var id = '';
    try {
      final prefs = await SharedPreferences.getInstance();
      id = prefs.getString(_key) ?? '';
      if (id.isEmpty) {
        const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
        final rnd = Random.secure();
        id = String.fromCharCodes(List.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))));
        await prefs.setString(_key, id);
      }
    } on Object {
      id = 'nostore';
    }
    return _cached = '$os app #$id';
  }
}
