import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/profile_form.dart';

/// After sign up (or before the first booking) when the name or mobile is missing.
class CompleteProfileScreen extends ConsumerWidget {
  const CompleteProfileScreen({super.key, this.next});
  final String? next;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = AppRoutes.safeNext(next) ?? AppRoutes.events;
    final profile = ref.watch(profileProvider);
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      appBar: TAppBar(
        title: 'Step 1 of 1',
        center: true,
        border: false,
        actions: [TextButton(onPressed: () => context.go(target), child: const Text('Later'))],
      ),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.error_outline,
          title: 'Could not load your profile',
          body: 'Check your connection and try again.',
          action: FilledButton(onPressed: () => ref.invalidate(profileProvider), child: const Text('Try again')),
        ),
        data: (p) => p == null
            ? const SizedBox.shrink()
            : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Complete your profile', style: context.text.headlineMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Societies use this to verify your ticket at the campus gate.',
                      style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 20),
                    ProfileForm(
                      profile: p,
                      submitLabel: 'Save profile and continue',
                      onSaved: (message) {
                        if (message != null) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                        }
                        context.go(target);
                      },
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
