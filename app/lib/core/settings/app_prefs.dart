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

  /// D-133: the society last opened on Organize (its slug).
  String? get lastOrg => _prefs.getString('ticklo_last_org');
  Future<void> setLastOrg(String slug) => _prefs.setString('ticklo_last_org', slug);

  /// D-132: ambassador code from a ?ref= link opened in the app, kept for 7 days
  /// per event (last link wins), like the website's `tl_ref_<event>` cookie. A code is
  /// public (the ambassador shares it), so SharedPreferences is fine.
  static const referralDays = 7;

  Future<void> rememberReferral(String eventId, String code, {DateTime? now}) =>
      _prefs.setString('ticklo_ref_$eventId', '$code|${(now ?? DateTime.now()).millisecondsSinceEpoch}');

  String? referralFor(String eventId, {DateTime? now}) {
    final parts = (_prefs.getString('ticklo_ref_$eventId') ?? '').split('|');
    final saved = parts.length == 2 ? int.tryParse(parts[1]) : null;
    if (saved == null) return null;
    final age = (now ?? DateTime.now()).difference(DateTime.fromMillisecondsSinceEpoch(saved));
    return age.inDays < referralDays && !age.isNegative ? parts[0] : null;
  }

  /// True the first time today this code's link was opened for this event (count it once a day).
  Future<bool> firstReferralOpenToday(String eventId, String code, {DateTime? now}) async {
    final key = 'ticklo_refclick_${eventId}_$code';
    final day = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    if (_prefs.getString(key) == day) return false;
    await _prefs.setString(key, day);
    return true;
  }
}

/// Overridden in main.dart with the loaded preferences.
final appPrefsProvider = Provider<AppPrefs>((ref) => throw UnimplementedError('appPrefsProvider is set in main.dart'));
