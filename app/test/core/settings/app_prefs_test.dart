import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ticklo/core/settings/app_prefs.dart';

// D-132: ambassador code from a link, kept 7 days like the website cookie
void main() {
  late AppPrefs prefs;
  final t0 = DateTime(2026, 12, 5, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = AppPrefs(await SharedPreferences.getInstance());
  });

  test('referral is kept for 7 days, last link wins', () async {
    expect(prefs.referralFor('e1', now: t0), isNull);
    await prefs.rememberReferral('e1', 'ALI', now: t0);
    expect(prefs.referralFor('e1', now: t0.add(const Duration(days: 6))), 'ALI');
    expect(prefs.referralFor('e1', now: t0.add(const Duration(days: 7))), isNull);
    expect(prefs.referralFor('e2', now: t0), isNull);
    await prefs.rememberReferral('e1', 'SARA', now: t0);
    expect(prefs.referralFor('e1', now: t0), 'SARA');
  });

  test('a link open is counted once a day', () async {
    expect(await prefs.firstReferralOpenToday('e1', 'ALI', now: t0), isTrue);
    expect(await prefs.firstReferralOpenToday('e1', 'ALI', now: t0.add(const Duration(hours: 2))), isFalse);
    expect(await prefs.firstReferralOpenToday('e1', 'ALI', now: t0.add(const Duration(days: 1))), isTrue);
  });
}
