import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/segmented_tabs.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// Log out (saved tickets leave this phone) and account deletion (AUTH-08, D-106).
class AccountAccessScreen extends ConsumerStatefulWidget {
  const AccountAccessScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  ConsumerState<AccountAccessScreen> createState() => _AccountAccessScreenState();
}

class _AccountAccessScreenState extends ConsumerState<AccountAccessScreen> {
  late int _tab = widget.initialTab;
  bool _busy = false;

  Future<void> _logout() async {
    setState(() => _busy = true);
    await ref.read(authRepositoryProvider).logout();
    if (mounted) context.go(AppRoutes.events);
  }

  Future<void> _delete() async {
    setState(() => _busy = true);
    try {
      await ref.read(accountRepositoryProvider).requestDeletion();
      ref.invalidate(deletionRequestedAtProvider);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Could not send the request. Check your internet and try again.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _card({
    required IconData icon,
    required Color tint,
    required String title,
    required String body,
    required List<Widget> actions,
  }) => TCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: tint.withValues(alpha: 0.14), shape: BoxShape.circle),
            child: Icon(icon, color: tint),
          ),
        ),
        const SizedBox(height: 14),
        Text(title, style: context.text.headlineSmall),
        const SizedBox(height: 6),
        Text(body, style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant)),
        const SizedBox(height: 18),
        ...actions,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final requestedAt = ref.watch(deletionRequestedAtProvider).value;
    final tab = requestedAt != null && _tab == 1 ? 2 : _tab;
    return Scaffold(
      appBar: const TAppBar(title: 'Account access'),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          SegmentedTabs(
            labels: const ['Log out', 'Delete', 'Requested'],
            selected: tab,
            onChanged: (i) => setState(() => _tab = i == 2 ? 1 : i),
          ),
          const SizedBox(height: 16),
          if (tab == 0)
            _card(
              icon: Icons.wifi_off_rounded,
              tint: context.tokens.warning,
              title: 'Log out of TickLO?',
              body:
                  'Saved offline tickets will be removed from this phone. You will need internet to log back in and '
                  'download your QR passes again.',
              actions: [
                FilledButton(onPressed: _busy ? null : _logout, child: const Text('Log out')),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => context.pop(), child: const Text('Stay logged in')),
              ],
            )
          else if (tab == 1)
            _card(
              icon: Icons.delete_outline,
              tint: context.tokens.danger,
              title: 'Delete your account?',
              body:
                  'TickLO deletes your profile and emails you. Tickets for upcoming events stop working. Records a society '
                  'needs for payments may be kept as the law requires.',
              actions: [
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: context.colors.error),
                  onPressed: _busy ? null : _delete,
                  child: const Text('Request deletion'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => context.pop(), child: const Text('Keep my account')),
                TextButton(
                  onPressed: () => launchUrl(Env.site('/account-deletion'), mode: LaunchMode.externalApplication),
                  child: const Text('What is deleted and what is kept'),
                ),
              ],
            )
          else
            _card(
              icon: Icons.hourglass_top_rounded,
              tint: context.tokens.info,
              title: 'Account deletion requested',
              body: requestedAt == null
                  ? 'You have not asked to delete your account.'
                  : 'You asked on ${formatShortDateTime(requestedAt)}. TickLO will process it soon and email you.',
              actions: [OutlinedButton(onPressed: () => context.pop(), child: const Text('Back'))],
            ),
        ],
      ),
    );
  }
}
