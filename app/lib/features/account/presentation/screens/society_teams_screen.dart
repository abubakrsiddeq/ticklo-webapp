import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';
import 'package:url_launcher/url_launcher.dart';

/// D-093 Your society teams: my role in each society, and Leave (an Owner
/// hands the society over first, on the website).
class SocietyTeamsScreen extends ConsumerWidget {
  const SocietyTeamsScreen({super.key});

  Future<void> _leave(BuildContext context, WidgetRef ref, Membership m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Leave ${m.orgName}?'),
        content: const Text('You lose access to this society. An owner can invite you again later.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Stay')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(accountRepositoryProvider).leave(m.orgId);
      messenger.showSnackBar(SnackBar(content: Text('You left ${m.orgName}.')));
    } on Object catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(friendlyDbError(e, fallback: 'Could not leave. Please try again.'))),
      );
    }
    ref
      ..invalidate(membershipsProvider)
      ..invalidate(scanEventsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(membershipsProvider);
    return Scaffold(
      appBar: TAppBar(
        title: 'Your society teams',
        subtitle: list.value == null ? null : '${list.value!.length} societ${list.value!.length == 1 ? 'y' : 'ies'}',
      ),
      body: list.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => MessageView(
          icon: Icons.wifi_off_rounded,
          title: 'Could not load',
          action: FilledButton(onPressed: () => ref.invalidate(membershipsProvider), child: const Text('Try again')),
        ),
        data: (rows) => rows.isEmpty
            ? const MessageView(
                icon: Icons.groups_outlined,
                title: 'No society teams',
                body: 'When a society invites you as a Member or Gate volunteer, it shows here.',
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  for (final m in rows) ...[
                    TCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Avatar(name: m.orgName, url: m.logoUrl, size: 46, square: true),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(m.orgName, style: context.text.titleMedium),
                                    const SizedBox(height: 4),
                                    Pill(
                                      m.roleLabel,
                                      tone: m.role == 'owner'
                                          ? PillTone.info
                                          : (m.role == 'member' ? PillTone.success : PillTone.neutral),
                                      dense: true,
                                    ),
                                  ],
                                ),
                              ),
                              if (m.role != 'owner')
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(64, 38),
                                    foregroundColor: context.colors.error,
                                  ),
                                  onPressed: () => _leave(context, ref, m),
                                  child: const Text('Leave'),
                                ),
                            ],
                          ),
                          if (m.role == 'owner') ...[
                            const SizedBox(height: 12),
                            const InfoBanner(
                              tone: PillTone.warning,
                              icon: Icons.shield_outlined,
                              title: 'You are the Owner of this society',
                              body: 'Hand over ownership to a Member before you can leave.',
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: () =>
                                  launchUrl(Env.site('/org/${m.orgSlug}/team'), mode: LaunchMode.externalApplication),
                              child: const Text('Hand over ownership'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
      ),
    );
  }
}
