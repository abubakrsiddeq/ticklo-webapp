import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:ticklo/core/security/secure_store.dart';
import 'package:ticklo/core/supabase/supabase_provider.dart';

/// The signed-in user, updated on login, logout and token refresh.
final authStateProvider = StreamProvider<User?>((ref) async* {
  final auth = ref.watch(supabaseClientProvider).auth;
  yield auth.currentUser;
  await for (final state in auth.onAuthStateChange) {
    // Logout, or the session ended on the server: nothing private stays on the phone.
    if (state.event == AuthChangeEvent.signedOut) await SecureStore.clearUserData();
    yield state.session?.user;
  }
});

final currentUserProvider = Provider<User?>((ref) {
  return ref.watch(authStateProvider).value ?? ref.watch(supabaseClientProvider).auth.currentUser;
});
