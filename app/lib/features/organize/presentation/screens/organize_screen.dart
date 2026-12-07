import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/presentation/screens/org_home_view.dart';
import 'package:ticklo/features/organize/presentation/widgets/invitations_banner.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_widgets.dart';

/// ORG tab (D-133): Organize home for the society I opened last, or a welcome
/// with "Register a society" when I do not run one yet.
class OrganizeScreen extends ConsumerWidget {
  const OrganizeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orgs = ref.watch(myOrgsProvider);
    final list = orgs.value;
    if (list == null) {
      if (orgs.hasError) {
        return Scaffold(
          body: MessageView(
            icon: Icons.wifi_off_rounded,
            title: 'Could not load your societies',
            body: actionError(orgs.error!, fallback: 'Check your connection and try again.'),
            action: FilledButton(onPressed: () => ref.invalidate(myOrgsProvider), child: const Text('Try again')),
          ),
        );
      }
      return const Scaffold(body: SafeArea(child: SkeletonList()));
    }
    if (list.isEmpty) return const _NoSociety();
    final last = ref.watch(appPrefsProvider).lastOrg;
    final slug = list.any((o) => o.slug == last) ? last! : list.first.slug;
    return OrgHomeView(slug: slug, inTab: true);
  }
}

class _NoSociety extends ConsumerWidget {
  const _NoSociety();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref
            ..invalidate(myOrgsProvider)
            ..invalidate(myInvitesProvider)
            ..invalidate(myTransfersProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
            children: [
              Text('Organize', style: context.text.headlineLarge),
              const SizedBox(height: 6),
              Text(
                'Run your society events on TickLO. It is free: students pay your society directly.',
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 18),
              const InvitationsBanner(),
              TCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('How TickLO works', style: context.text.titleLarge),
                    const SizedBox(height: 14),
                    for (final (i, step) in const [
                      (
                        'Register your society',
                        'Name, university, logo and LinkedIn. TickLO checks it, usually within 24 hours.',
                      ),
                      (
                        'Create an event',
                        'Poster, tickets and your payment accounts. Most events take about 5 minutes.',
                      ),
                      ('Approve and scan', 'Check payment screenshots in one tap, then scan QR tickets at the gate.'),
                    ].indexed) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: context.tokens.successContainer,
                            child: Text(
                              '${i + 1}',
                              style: context.text.labelLarge?.copyWith(color: context.tokens.success),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(step.$1, style: context.text.titleSmall),
                                Text(
                                  step.$2,
                                  style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                    ],
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => context.push(AppRoutes.registerSociety),
                        icon: const Icon(Icons.add_business_outlined),
                        label: const Text('Register a society'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const HelpCard(societyName: 'not registered yet', title: 'Questions first?'),
            ],
          ),
        ),
      ),
    );
  }
}
