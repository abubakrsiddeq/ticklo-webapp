import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';
import 'package:ticklo/features/account/presentation/widgets/delete_account_tile.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';
import 'package:url_launcher/url_launcher.dart';

class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final name = user?.userMetadata?['full_name'] as String?;
    // Only gate volunteers and organizers with an event today see Event day.
    final canScan = (ref.watch(scanEventsProvider).value ?? const []).isNotEmpty;

    void open(String path) => launchUrl(Env.site(path), mode: LaunchMode.externalApplication);

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Not logged in', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text('Log in to book tickets and keep them on your phone.', style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 16),
                    FilledButton(onPressed: () => context.push(AppRoutes.login), child: const Text('Log in')),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => context.push(AppRoutes.signup),
                      child: const Text('Create account'),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: CircleAvatar(
                  radius: 24,
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: theme.colorScheme.onPrimary,
                  child: Text(((name?.isNotEmpty == true ? name! : user.email ?? '?')[0]).toUpperCase()),
                ),
                title: Text(name?.isNotEmpty == true ? name! : 'TickLO user', style: theme.textTheme.titleMedium),
                subtitle: Text(user.email ?? ''),
              ),
            ),
          if (canScan) ...[
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: Icon(Icons.qr_code_scanner, color: theme.colorScheme.primary, size: 32),
                title: const Text('Event day: scan tickets'),
                subtitle: const Text('Let people in at the gate'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(AppRoutes.eventDay),
              ),
            ),
          ],
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.groups_outlined),
                  title: const Text('Run a society?'),
                  subtitle: const Text('The organizer dashboard is on the website'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => open('/org'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.help_outline),
                  title: const Text('Help and contact'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => open('/contact'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy policy'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => open('/privacy'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of use'),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => open('/terms'),
                ),
              ],
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => ref.read(authRepositoryProvider).logout(),
              icon: const Icon(Icons.logout),
              label: const Text('Log out'),
            ),
            const SizedBox(height: 16),
            // D-106: both app stores require account deletion inside the app
            const Card(child: DeleteAccountTile()),
          ],
          const SizedBox(height: 32),
          const Center(child: TickloLogo(height: 24)),
          const SizedBox(height: 8),
          Center(child: Text('TickLO by BKR Tech Solutions', style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}
