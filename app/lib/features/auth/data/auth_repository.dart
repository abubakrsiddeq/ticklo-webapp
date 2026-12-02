import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/security/secure_store.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';
import 'package:ticklo/features/auth/domain/apple_nonce.dart';
import 'package:ticklo/features/auth/domain/auth_failure.dart';

/// Same rules and messages as web/app/(auth)/actions.ts. Supabase Auth's own
/// rate limits protect these calls (the web's extra per-IP limits run in
/// Next.js and do not apply to the app, see D-100).
class AuthRepository {
  AuthRepository(this._db);
  final SupabaseClient _db;

  Future<void> login({required String email, required String password}) async {
    try {
      final res = await _db.auth.signInWithPassword(email: email.trim().toLowerCase(), password: password);
      final user = res.user;
      if (user == null) throw AuthFailure('Wrong email or password.');
      await ensureNotSuspended(user);
    } on AuthException catch (e) {
      if (RegExp('confirm', caseSensitive: false).hasMatch(e.message)) {
        throw AuthFailure('Please confirm your email first. Check your inbox for the link.', code: 'unconfirmed');
      }
      if (e.statusCode == '429') throw AuthFailure('Too many attempts. Please wait a few minutes and try again.');
      throw AuthFailure('Wrong email or password.');
    }
  }

  /// AUTH-09: suspended users are blocked, whichever way they logged in.
  Future<void> ensureNotSuspended(User user) async {
    final profile = await _db.from('profiles').select('is_suspended').eq('id', user.id).maybeSingle();
    if (profile?['is_suspended'] == true) {
      await _db.auth.signOut();
      throw AuthFailure('Your account is suspended. Contact TickLO support.');
    }
  }

  /// AUTH-02 Google login (D-107): Supabase OAuth in the browser, like the website.
  /// It returns to the app on [Env.oauthRedirect] (PKCE: the code is useless
  /// without the verifier kept in the phone's secure storage). The first login
  /// creates the account. Finishes later, when the app is opened by the link:
  /// watch the auth state for the signed-in user.
  Future<void> startGoogleLogin() => _startOAuth(OAuthProvider.google, 'Google');

  /// AUTH-02 Apple login (D-053, D-107). iPhone: Apple's own sheet (Face ID), the
  /// identity token goes to Supabase with a nonce. Android: the browser flow.
  /// Returns true when the login finished here (iPhone); false when it continues
  /// in the browser (Android).
  Future<bool> loginWithApple() async {
    if (!Platform.isIOS) {
      await _startOAuth(OAuthProvider.apple, 'Apple');
      return false;
    }
    final nonce = AppleNonce.generate();
    final AuthorizationCredentialAppleID credential;
    try {
      credential = await SignInWithApple.getAppleIDCredential(
        scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
        nonce: nonce.hashed,
      );
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) throw AuthFailure('', code: 'cancelled');
      throw AuthFailure('Apple login did not work. Please try again.');
    }
    final idToken = credential.identityToken;
    if (idToken == null) throw AuthFailure('Apple login did not work. Please try again.');
    try {
      final res = await _db.auth.signInWithIdToken(provider: OAuthProvider.apple, idToken: idToken, nonce: nonce.raw);
      final user = res.user;
      if (user == null) throw AuthFailure('Apple login did not work. Please try again.');
      await ensureNotSuspended(user);
      // Apple sends the name only on the very first login: keep it if the profile has none.
      final name = [credential.givenName, credential.familyName].whereType<String>().join(' ').trim();
      if (name.length >= 2) await _fillNameIfMissing(user.id, name);
      return true;
    } on AuthException catch (e) {
      if (e.statusCode == '429') throw AuthFailure('Too many attempts. Please wait a few minutes and try again.');
      throw AuthFailure('Apple login is not available right now.');
    }
  }

  Future<void> _startOAuth(OAuthProvider provider, String name) async {
    try {
      final launched = await _db.auth.signInWithOAuth(provider, redirectTo: Env.oauthRedirect);
      if (!launched) throw AuthFailure('Could not open the $name login page.');
    } on AuthException {
      throw AuthFailure('$name login is not available right now.');
    }
  }

  Future<void> _fillNameIfMissing(String userId, String name) async {
    try {
      final row = await _db.from('profiles').select('full_name').eq('id', userId).maybeSingle();
      if ((row?['full_name'] as String? ?? '').trim().isEmpty) {
        await _db.from('profiles').update({'full_name': name}).eq('id', userId);
      }
    } on Object {
      // Not important enough to fail the login: checkout asks for the name (AUTH-06).
    }
  }

  /// Returns true when the user must confirm their email before logging in.
  Future<bool> signup({required String fullName, required String email, required String password}) async {
    try {
      final res = await _db.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {'full_name': fullName.trim()},
        // The confirm link opens the website, which confirms the account (D-052).
        emailRedirectTo: Env.site('/auth/confirm?next=%2F').toString(),
      );
      // D-054: an already registered email gets a fake user with no identities.
      if (res.user != null && (res.user!.identities?.isEmpty ?? true)) {
        throw AuthFailure('This email already has a TickLO account. Please log in instead.', code: 'exists');
      }
      return res.session == null;
    } on AuthException catch (e) {
      if (RegExp('already registered|already exists', caseSensitive: false).hasMatch(e.message)) {
        throw AuthFailure('An account with this email already exists. Try logging in.', code: 'exists');
      }
      if (e.statusCode == '429') throw AuthFailure('Too many attempts. Please wait a few minutes and try again.');
      if (RegExp('password', caseSensitive: false).hasMatch(e.message)) throw AuthFailure(e.message);
      throw AuthFailure('Could not create your account. Please try again.');
    }
  }

  Future<void> resendConfirmation(String email) async {
    try {
      await _db.auth.resend(
        type: OtpType.signup,
        email: email.trim().toLowerCase(),
        emailRedirectTo: Env.site('/auth/confirm?next=%2F').toString(),
      );
    } on AuthException {
      // Same answer whether or not the email exists (no account enumeration)
    }
  }

  /// AUTH-03: reset link by email. The link opens the website, where the new
  /// password is set (same redirect as the website's reset form). Same answer
  /// whether or not the email exists.
  Future<void> sendPasswordReset(String email) async {
    try {
      await _db.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: Env.site('/auth/confirm?next=/reset-password/update').toString(),
      );
    } on AuthException catch (e) {
      if (e.statusCode == '429') throw AuthFailure('Too many attempts. Please wait a few minutes and try again.');
    }
  }

  /// Ends the session on the server and deletes everything private from the
  /// phone (saved tickets and QR codes), even when there is no internet.
  Future<void> logout() async {
    try {
      await _db.auth.signOut();
    } finally {
      await SecureStore.clearUserData();
    }
  }
}

final authRepositoryProvider = Provider((ref) => AuthRepository(ref.watch(supabaseClientProvider)));
