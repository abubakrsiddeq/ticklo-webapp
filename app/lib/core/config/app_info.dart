import 'package:flutter/foundation.dart';

/// D-142: this app's version and build number, the "1.0.4+5" in pubspec.yaml.
/// A test checks they match, so change both together. The build number is
/// what "Update required" compares with site_settings.app_min_build.
abstract final class AppInfo {
  static const version = '1.0.5';
  static const build = 6;

  static const _playStore = 'https://play.google.com/store/apps/details?id=com.bkrtechsolutions.ticklo';

  /// Set this once the App Store listing exists; until then iPhones open the
  /// TickLO website, which links to the current app.
  static const String? appStoreUrl = null;

  /// Where "Update TickLO" goes on this phone (null: the website).
  static String? get storeUrl => defaultTargetPlatform == TargetPlatform.android ? _playStore : appStoreUrl;
}
