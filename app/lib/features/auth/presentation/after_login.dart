import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';

/// Where to go once someone has logged in: the page they came from, after
/// "Complete your profile" when their name or mobile number is missing.
Future<void> goAfterLogin(BuildContext context, WidgetRef ref, String? next) =>
    goAfterLoginWith(GoRouter.of(context), ref, next);

/// Same, with the router itself, so it still works when the login screen is
/// gone by the time the profile answers (Google / Apple login in the browser).
Future<void> goAfterLoginWith(GoRouter router, WidgetRef ref, String? next) async {
  final target = AppRoutes.safeNext(next) ?? AppRoutes.events;
  ref.invalidate(profileProvider);
  try {
    final profile = await ref.read(profileProvider.future);
    if (profile != null && !profile.isComplete) {
      router.go(AppRoutes.completeProfile(target));
      return;
    }
  } on Object {
    // No profile answer: continue, booking asks for missing details.
  }
  router.go(target);
}

/// Screens a logged-in person has no reason to stay on.
bool isAuthRoute(String path) => const {
  AppRoutes.login,
  AppRoutes.signup,
  AppRoutes.forgotPassword,
  AppRoutes.checkEmailPattern,
  AppRoutes.intro,
}.contains(path);
