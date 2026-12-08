import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/account_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/scanner/presentation/scanner_providers.dart';

/// Accepts a team invite through the website's own action (it checks the email
/// and the token again), then opens Event day (gate volunteers) or Organize.
/// Used here and by the invite link screen (D-143).
Future<void> acceptTeamInvite(
  BuildContext context,
  WidgetRef ref, {
  required String token,
  required String orgName,
  required String role,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final res = await ref.read(orgActionsProvider).run('org.acceptInvite', [token]);
    ref
      ..invalidate(myInvitesProvider)
      ..invalidate(myTransfersProvider)
      ..invalidate(myOrgsProvider)
      ..invalidate(membershipsProvider)
      ..invalidate(scanEventsProvider)
      ..invalidate(inviteLinkProvider(token));
    messenger.showSnackBar(SnackBar(content: Text('Welcome to $orgName!')));
    if (!context.mounted) return;
    final slug = Uri.tryParse(res.redirect ?? '')?.pathSegments;
    if (role == 'scanner') {
      context.go(AppRoutes.eventDay);
    } else if (slug != null && slug.length >= 2 && slug.first == 'org') {
      await ref.read(appPrefsProvider).setLastOrg(slug[1]);
      if (context.mounted) context.go(AppRoutes.organize);
    }
  } on Object catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
  }
}

/// ORG-02 invitations (D-093, D-133): team invites sent to my email and owner
/// hand-overs waiting for me.
class InvitationsScreen extends ConsumerStatefulWidget {
  const InvitationsScreen({super.key});

  @override
  ConsumerState<InvitationsScreen> createState() => _InvitationsScreenState();
}

class _InvitationsScreenState extends ConsumerState<InvitationsScreen> {
  String? _busy;

  void _refreshAll() {
    ref
      ..invalidate(myInvitesProvider)
      ..invalidate(myTransfersProvider)
      ..invalidate(myOrgsProvider)
      ..invalidate(membershipsProvider)
      ..invalidate(scanEventsProvider);
  }

  Future<void> _accept(TeamInvite i) async {
    setState(() => _busy = i.id);
    try {
      await acceptTeamInvite(context, ref, token: i.token, orgName: i.orgName, role: i.role);
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _respond(OwnerTransferRequest t, bool accept) async {
    setState(() => _busy = t.id);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(orgActionsProvider).run('team.respondTransfer', [t.orgSlug, t.id, accept]);
      _refreshAll();
      messenger.showSnackBar(
        SnackBar(content: Text(accept ? 'You are now the Owner of ${t.orgName}.' : 'Hand-over declined.')),
      );
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invites = ref.watch(myInvitesProvider);
    final transfers = ref.watch(myTransfersProvider);
    final i = invites.value ?? const <TeamInvite>[];
    final t = transfers.value ?? const <OwnerTransferRequest>[];
    final loading = invites.isLoading || transfers.isLoading;
    final tk = context.tokens;
    return Scaffold(
      appBar: const TAppBar(title: 'Invitations'),
      body: RefreshIndicator(
        onRefresh: () async => _refreshAll(),
        child: (i.isEmpty && t.isEmpty)
            ? ListView(
                children: [
                  const SizedBox(height: 80),
                  if (loading)
                    const Center(child: CircularProgressIndicator())
                  else
                    const MessageView(
                      icon: Icons.mark_email_read_outlined,
                      title: 'No invitations',
                      body: 'When a society invites you to its team, it shows here and in your email.',
                    ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  for (final x in t) ...[
                    TCard(
                      borderColor: tk.warning.withValues(alpha: 0.45),
                      borderWidth: 1.5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Pill(
                            'Accept within ${x.expiresAt.difference(DateTime.now()).inDays.clamp(0, 7)} days',
                            tone: PillTone.warning,
                            icon: Icons.schedule,
                            dense: true,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Avatar(name: x.orgName, url: x.orgLogo, size: 48, square: true),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text('Owner hand-over for ${x.orgName}', style: context.text.titleMedium),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: tk.surfaceLow, borderRadius: BorderRadius.circular(12)),
                            child: Text(
                              'As Owner you control payment accounts, team roles and the society profile. The current Owner becomes a Member.',
                              style: context.text.bodySmall,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: tk.warning,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: _busy == null ? () => _respond(x, true) : null,
                                  child: const Text('Accept ownership'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busy == null ? () => _respond(x, false) : null,
                                  child: const Text('Decline'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final x in i) ...[
                    TCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Avatar(name: x.orgName, url: x.orgLogo, size: 48, square: true),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Pill('Team invite', tone: PillTone.success, dense: true),
                                    const SizedBox(height: 6),
                                    Text(
                                      'You are invited to ${x.orgName} as ${x.roleLabel}',
                                      style: context.text.titleMedium,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            x.role == 'member'
                                ? 'You will help run events, check payments and sell at the desk.'
                                : 'You will be able to scan tickets at the gate on event day.',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _busy == null ? () => _accept(x) : null,
                              child: Text(_busy == x.id ? 'Joining…' : 'Accept'),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Not for you? Just leave it. The invite ends on its own.',
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                          ),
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
