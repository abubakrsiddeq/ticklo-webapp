import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:ticklo/core/config/app_info.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/permission_primer.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/system/data/app_gate_repository.dart';
import 'package:ticklo/features/system/presentation/app_gate_view.dart';

/// M9 (D-142): "Update required", "Quick maintenance" and the build number.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  test('AppInfo matches the version in pubspec.yaml', () {
    final m = RegExp(r'^version:\s*(\S+)\+(\d+)', multiLine: true).firstMatch(File('pubspec.yaml').readAsStringSync());
    expect(m, isNotNull);
    expect(AppInfo.version, m!.group(1));
    expect(AppInfo.build, int.parse(m.group(2)!));
  });

  test('the gate opens unless TickLO asks', () {
    expect(AppGate.open.needsUpdate, isFalse);
    expect(AppGate.open.underMaintenance, isFalse);
    expect(const AppGate(minBuild: AppInfo.build).needsUpdate, isFalse);
    expect(const AppGate(minBuild: AppInfo.build + 1).needsUpdate, isTrue);
    expect(const AppGate(maintenance: '  ').underMaintenance, isFalse);
    expect(const AppGate(maintenance: 'Back at 4 AM').underMaintenance, isTrue);
  });

  Profile profile({bool admin = false}) => Profile(
    id: 'u',
    email: 'a@b.pk',
    fullName: 'Ali',
    phone: null,
    university: null,
    avatarUrl: null,
    deletionRequestedAt: null,
    isAdmin: admin,
  );

  Future<void> pump(WidgetTester tester, AppGate gate, {bool admin = false}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appGateProvider.overrideWith((ref) async => gate),
          profileProvider.overrideWith((ref) async => profile(admin: admin)),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          builder: (context, child) => AppGateView(child: child!),
          home: const Scaffold(body: Text('The app')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('an old build must update', (tester) async {
    await pump(tester, const AppGate(minBuild: AppInfo.build + 1));
    expect(find.text('Update required'), findsOneWidget);
    expect(find.text('Update TickLO'), findsOneWidget);
    expect(find.text('The app'), findsNothing);
  });

  testWidgets('maintenance shows the saved tickets way out', (tester) async {
    await pump(tester, const AppGate(maintenance: 'TickLO is updating for a few minutes.'));
    expect(find.text('Quick maintenance'), findsOneWidget);
    expect(find.text('Open my saved tickets'), findsOneWidget);
  });

  testWidgets('admins get in during maintenance', (tester) async {
    await pump(tester, const AppGate(maintenance: 'TickLO is updating for a few minutes.'), admin: true);
    expect(find.text('The app'), findsOneWidget);
  });

  testWidgets('open gate shows the app', (tester) async {
    await pump(tester, AppGate.open);
    expect(find.text('The app'), findsOneWidget);
  });

  testWidgets('permission explainer has Continue and Not now', (tester) async {
    var went = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: PrimerCard(kind: PrimerKind.camera, onContinue: () => went = true, onNotNow: () {}),
        ),
      ),
    );
    expect(find.text('Allow camera access'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    expect(went, isTrue);
  });
}
