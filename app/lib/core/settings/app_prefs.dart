import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Non-private app settings on the phone (SharedPreferences is fine here:
/// nothing personal is stored, see SECURITY.md). Loaded once in main.dart.
class AppPrefs {
  AppPrefs(this._prefs);
  final SharedPreferences _prefs;

  static const _introSeen = 'ticklo_intro_seen';

  bool get introSeen => _prefs.getBool(_introSeen) ?? false;
  Future<void> markIntroSeen() => _prefs.setBool(_introSeen, true);

  /// Event day: the first-time guide was shown for this job ('gate' / 'desk').
  bool guideSeen(String job) => _prefs.getBool('ticklo_guide_$job') ?? false;
  Future<void> markGuideSeen(String job) => _prefs.setBool('ticklo_guide_$job', true);

  /// Event day: the job this phone did last ("Last time" marker).
  String? get lastJob => _prefs.getString('ticklo_last_job');
  Future<void> setLastJob(String job) => _prefs.setString('ticklo_last_job', job);
}

/// Overridden in main.dart with the loaded preferences.
final appPrefsProvider = Provider<AppPrefs>((ref) => throw UnimplementedError('appPrefsProvider is set in main.dart'));
