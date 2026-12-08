import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/menu_list.dart';
import 'package:ticklo/features/ambassador/data/ambassador_repository.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/notifications/data/inbox_repository.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// Profile tab: who I am, my roles (gate volunteer, society teams, student)
/// and everything about my account.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const _LoggedOut();
    final profile = ref.watch(profileProvider).value;
    final unread = ref.watch(inboxUnreadProvider);
    final scan = ref.watch(scanEventsProvider).value ?? const [];
    final teams = ref.watch(membershipsProvider).value ?? const [];
    final ambassador = ref.watch(myAmbassadorEventsProvider).value ?? const [];
    final invites =
        (ref.watch(myInvitesProvider).value?.length ?? 0) + (ref.watch(myTransfersProvider).value?.length ?? 0);
    final roles = scan.length + teams.length + 1;
    final name = profile?.displayName ?? (user.userMetadata?['full_name'] as String? ?? user.email ?? '');

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref
              ..invalidate(profileProvider)
              ..invalidate(membershipsProvider)
              ..invalidate(scanEventsProvider)
              ..invalidate(myAmbassadorEventsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
            children: [
              Row(
                children: [
                  Expanded(child: Text('Account', style: context.text.headlineMedium)),
                  CircleIconButton(
                    icon: Icons.settings_outlined,
                    tooltip: 'Settings and help',
                    onPressed: () => context.push(AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TCard(
                onTap: () => context.push(AppRoutes.editProfile),
                child: Row(
                  children: [
                    Avatar(name: name, url: profile?.avatarUrl, size: 60),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                          if (profile?.university != null)
                            Text(profile!.university!.labelWithCity, style: context.text.bodySmall),
                          Text(
                            user.email ?? '',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: const Size(56, 38)),
                      onPressed: () => context.push(AppRoutes.editProfile),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
              ),
              if (profile != null && !profile.isComplete) ...[
                const SizedBox(height: 10),
                TCard(
                  color: context.tokens.warningContainer,
                  onTap: () => context.push(AppRoutes.editProfile),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: context.tokens.warning),
                      const SizedBox(width: 10),
                      const Expanded(child: Text('Add your mobile number so societies can reach you.')),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(child: Text('My roles', style: context.text.headlineSmall)),
                  Text(
                    '$roles active',
                    style: context.text.labelMedium?.copyWith(color: context.colors.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              for (final s in scan) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => context.push(AppRoutes.eventDay),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: context.tokens.night, borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Pill(s.isOrganizer ? 'Organizer' : 'Gate volunteer', tone: PillTone.brand, dense: true),
                              const SizedBox(height: 6),
                              Text(s.name, style: context.text.titleLarge?.copyWith(color: context.tokens.onNight)),
                              Text(
                                'Scan QR tickets · ${formatRelativeDay(s.startsAt, DateTime.now())}',
                                style: context.text.bodySmall?.copyWith(
                                  color: context.tokens.onNight.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size(90, 40)),
                          onPressed: () => context.push(AppRoutes.eventDay),
                          child: const Text('Event day'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              for (final m in teams) ...[
                TCard(
                  onTap: () => context.push(AppRoutes.societyTeams),
                  child: Row(
                    children: [
                      Avatar(name: m.orgName, url: m.logoUrl, size: 40, square: true),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${m.roleLabel} · ${m.orgName}', style: context.text.titleSmall),
                            Text(
                              m.role != 'scanner'
                                  ? 'Verify payments & manage events'
                                  : scan.any((s) => s.orgName == m.orgName)
                                  ? 'Scan tickets at the gate'
                                  // D-120: on the team, but the organizer has not added
                                  // them to an event yet, so Event day is empty.
                                  : 'Not added to an event yet. Ask the organizer to add you.',
                              style: context.text.bodySmall?.copyWith(
                                color: m.role == 'scanner' && !scan.any((s) => s.orgName == m.orgName)
                                    ? context.tokens.warning
                                    : context.colors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              TCard(
                color: context.tokens.surfaceLow,
                child: Row(
                  children: [
                    Icon(Icons.school_outlined, color: context.colors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Student${profile?.university != null ? ' · ${profile!.university!.label}' : ''}',
                            style: context.text.titleSmall,
                          ),
                          Text(
                            'Book tickets & join competitions',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              MenuList(
                items: [
                  MenuItem(
                    icon: Icons.notifications_none_rounded,
                    label: 'Notifications',
                    trailing: unread == 0 ? null : Pill('$unread', tone: PillTone.success, dense: true),
                    onTap: () => context.push(AppRoutes.notifications),
                  ),
                  MenuItem(
                    icon: Icons.history_rounded,
                    label: 'My history',
                    onTap: () => context.push(AppRoutes.myHistory),
                  ),
                  MenuItem(
                    icon: Icons.campaign_outlined,
                    label: 'My ambassador page',
                    trailing: ambassador.isEmpty
                        ? null
                        : Pill('${ambassador.length}', tone: PillTone.success, dense: true),
                    onTap: () => context.push(AppRoutes.myAmbassador),
                  ),
                  MenuItem(
                    icon: Icons.groups_outlined,
                    label: 'Your society teams',
                    onTap: () => context.push(AppRoutes.societyTeams),
                  ),
                  // D-133: organizer screens are native now.
                  if (teams.any((m) => m.role != 'scanner'))
                    MenuItem(
                      icon: Icons.dashboard_customize_outlined,
                      label: 'Organize',
                      onTap: () => context.go(AppRoutes.organize),
                    )
                  else
                    MenuItem(
                      icon: Icons.add_business_outlined,
                      label: 'Register a society',
                      onTap: () => context.push(AppRoutes.registerSociety),
                    ),
                  MenuItem(
                    icon: Icons.mark_email_unread_outlined,
                    label: 'Invitations',
                    trailing: invites == 0 ? null : Pill('$invites', tone: PillTone.warning, dense: true),
                    onTap: () => context.push(AppRoutes.invitations),
                  ),
                  MenuItem(
                    icon: Icons.qr_code_scanner_rounded,
                    label: 'Event day',
                    onTap: () => context.push(AppRoutes.eventDay),
                  ),
                  // D-141: the admin screens, only for the TickLO team.
                  if (profile?.isAdmin == true)
                    MenuItem(
                      icon: Icons.admin_panel_settings_outlined,
                      label: 'TickLO admin',
                      onTap: () => context.push(AppRoutes.admin),
                    ),
                  MenuItem(
                    icon: Icons.help_outline,
                    label: 'Settings and help',
                    onTap: () => context.push(AppRoutes.settings),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              const Center(child: TickloLogo(height: 22)),
              const SizedBox(height: 6),
              Center(child: Text('TickLO se ticket lo, befikar raho!', style: context.text.bodySmall)),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoggedOut extends StatelessWidget {
  const _LoggedOut();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: MessageView(
                icon: Icons.person_outline,
                title: 'You are not logged in',
                body: 'Log in to book tickets, keep them on your phone and see your history.',
                action: Column(
                  children: [
                    FilledButton(onPressed: () => context.push(AppRoutes.login), child: const Text('Log in')),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      onPressed: () => context.push(AppRoutes.signup),
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ),
            ),
            TextButton(onPressed: () => context.push(AppRoutes.settings), child: const Text('Help, privacy and terms')),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
