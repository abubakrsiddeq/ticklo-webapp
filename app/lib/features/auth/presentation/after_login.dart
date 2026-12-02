import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';

/// Where to go once someone has logged in: the page they came from, after
/// "Complete your profile" when their name or mobile number is missing.
Future<void> goAfterLogin(BuildContext context, WidgetRef ref, String? next) async {
  final target = AppRoutes.safeNext(next) ?? AppRoutes.events;
  ref.invalidate(profileProvider);
  try {
    final profile = await ref.read(profileProvider.future);
    if (!context.mounted) return;
    if (profile != null && !profile.isComplete) {
      context.go(AppRoutes.completeProfile(target));
      return;
    }
  } on Object {
    // No profile answer (network): continue, booking asks for missing details.
  }
  if (context.mounted) context.go(target);
}
