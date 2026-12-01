import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/env.dart';

/// Thrown with a message that is safe to show to the user.
class AuthFailure implements Exception {
  AuthFailure(this.message, {this.code});
  final String message;
  final String? code;
  @override
  String toString() => message;
}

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
      // AUTH-09: suspended users are blocked
      final profile = await _db.from('profiles').select('is_suspended').eq('id', user.id).maybeSingle();
      if (profile?['is_suspended'] == true) {
        await _db.auth.signOut();
        throw AuthFailure('Your account is suspended. Contact TickLO support.');
      }
    } on AuthException catch (e) {
      if (RegExp('confirm', caseSensitive: false).hasMatch(e.message)) {
        throw AuthFailure('Please confirm your email first. Check your inbox for the link.', code: 'unconfirmed');
      }
      if (e.statusCode == '429') throw AuthFailure('Too many attempts. Please wait a few minutes and try again.');
      throw AuthFailure('Wrong email or password.');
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

  Future<void> logout() => _db.auth.signOut();
}

final authRepositoryProvider = Provider((ref) => AuthRepository(Supabase.instance.client));

/// The signed-in user, updated on login, logout and token refresh.
final authStateProvider = StreamProvider<User?>((ref) async* {
  final auth = Supabase.instance.client.auth;
  yield auth.currentUser;
  await for (final state in auth.onAuthStateChange) {
    yield state.session?.user;
  }
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).value ?? Supabase.instance.client.auth.currentUser;
});
