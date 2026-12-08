import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/presentation/screens/invite_link_screen.dart';

/// D-143: the team invite link from the email opens this screen in the app.
void main() {
  GoogleFonts.config.allowRuntimeFetching = false;
  const token = 'tok';
  final me = User(
    id: 'u1',
    email: 'Sara@Example.com',
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01',
  );
  InviteLink invite({String email = 'sara@example.com', String state = 'open', String role = 'member'}) =>
      InviteLink(orgName: 'An Nakhlah', orgSlug: 'an-nakhlah', email: email, role: role, state: state);

  Future<void> pump(WidgetTester tester, {User? user, InviteLink? link}) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(user),
          inviteLinkProvider(token).overrideWith((ref) async => link),
        ],
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const InviteLinkScreen(token: token),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('an open invite for my email (any case) can be accepted', (tester) async {
    await pump(tester, user: me, link: invite());
    expect(find.text('An Nakhlah invited you to join as a team member'), findsOneWidget);
    expect(find.text('Accept invite'), findsOneWidget);
  });

  testWidgets('gate volunteer invite says so', (tester) async {
    await pump(
      tester,
      user: me,
      link: invite(role: 'scanner'),
    );
    expect(find.text('An Nakhlah invited you to join as a gate volunteer'), findsOneWidget);
  });

  testWidgets('an invite for another email offers to switch account, not Accept', (tester) async {
    await pump(
      tester,
      user: me,
      link: invite(email: 'ali@example.com'),
    );
    expect(find.text('This invite is for another email'), findsOneWidget);
    expect(find.text('Log out and switch account'), findsOneWidget);
    expect(find.text('Accept invite'), findsNothing);
  });

  for (final (state, title) in [
    ('accepted', 'This invite was already accepted'),
    ('revoked', 'This invite was cancelled'),
    ('expired', 'This invite has expired'),
  ]) {
    testWidgets('$state invite cannot be accepted', (tester) async {
      await pump(
        tester,
        user: me,
        link: invite(state: state),
      );
      expect(find.text(title), findsOneWidget);
      expect(find.text('Accept invite'), findsNothing);
    });
  }

  testWidgets('unknown link', (tester) async {
    await pump(tester, user: me);
    expect(find.text('This invite link is not valid'), findsOneWidget);
  });

  testWidgets('logged out: asks to log in first', (tester) async {
    await pump(tester, link: invite());
    expect(find.text('Log in to see this invite'), findsOneWidget);
    expect(find.text('Accept invite'), findsNothing);
  });
}
