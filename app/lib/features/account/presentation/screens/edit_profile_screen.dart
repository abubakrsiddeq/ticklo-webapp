import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/profile_form.dart';

/// AUTH-04 edit profile: photo, name, mobile, university.
class EditProfileScreen extends ConsumerWidget {
  const EditProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);
    return Scaffold(
      appBar: const TAppBar(title: 'Edit profile'),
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
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
                child: ProfileForm(
                  profile: p,
                  submitLabel: 'Save profile',
                  showEmail: true,
                  onSaved: (message) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message ?? 'Profile saved.')));
                    context.pop();
                  },
                ),
              ),
      ),
    );
  }
}
