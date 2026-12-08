import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/presentation/screens/invitations_screen.dart';

/// ORG-03 / EML-09 in the app (D-143): the team invite link from the email
/// (`/invite/<token>`), the same states as the website's invite page. Opening
/// the link only shows the invite: joining needs a tap on Accept.
class InviteLinkScreen extends ConsumerStatefulWidget {
  const InviteLinkScreen({super.key, required this.token});
  final String token;

  @override
  ConsumerState<InviteLinkScreen> createState() => _InviteLinkScreenState();
}

class _InviteLinkScreenState extends ConsumerState<InviteLinkScreen> {
  bool _busy = false;

  String get _here => AppRoutes.invite(widget.token);

  Future<void> _accept(InviteLink i) async {
    setState(() => _busy = true);
    try {
      await acceptTeamInvite(context, ref, token: widget.token, orgName: i.orgName, role: i.role);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _switchAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out and switch account?'),
        content: const Text('Tickets saved on this phone leave it. They come back when you log in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    await ref.read(authRepositoryProvider).logout();
    if (mounted) context.go(AppRoutes.loginNext(_here));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final invite = ref.watch(inviteLinkProvider(widget.token));
    final home = TextButton(onPressed: () => context.go(AppRoutes.events), child: const Text('Go to home'));

    Widget body;
    if (user == null) {
      body = MessageView(
        icon: Icons.group_add_outlined,
        title: 'Log in to see this invite',
        body: 'Use the email address the invite was sent to.',
        action: FilledButton(onPressed: () => context.push(AppRoutes.loginNext(_here)), child: const Text('Log in')),
      );
    } else if (invite.isLoading && !invite.hasValue) {
      body = const Center(child: CircularProgressIndicator());
    } else if (invite.hasError && !invite.hasValue) {
      body = MessageView(
        icon: Icons.wifi_off_rounded,
        title: 'Could not load this invite',
        body: actionError(invite.error!, fallback: 'Check your connection and try again.'),
        action: FilledButton(
          onPressed: () => ref.invalidate(inviteLinkProvider(widget.token)),
          child: const Text('Try again'),
        ),
      );
    } else {
      final i = invite.value;
      if (i == null) {
        body = MessageView(
          icon: Icons.link_off,
          title: 'This invite link is not valid',
          body: 'Ask the society for a new invite.',
          danger: true,
          action: home,
        );
      } else if (!i.isOpen) {
        body = MessageView(
          icon: Icons.event_busy_outlined,
          title: switch (i.state) {
            'accepted' => 'This invite was already accepted',
            'revoked' => 'This invite was cancelled',
            _ => 'This invite has expired',
          },
          body: 'Ask the society owner for a new one.',
          action: home,
        );
      } else if (!i.isFor(user.email)) {
        body = MessageView(
          icon: Icons.alternate_email,
          title: 'This invite is for another email',
          body: 'It was sent to ${i.email}, but you are logged in as ${user.email ?? 'another account'}.',
          action: OutlinedButton(
            onPressed: _busy ? null : _switchAccount,
            child: const Text('Log out and switch account'),
          ),
        );
      } else {
        body = _open(context, i, home);
      }
    }

    return Scaffold(
      appBar: const TAppBar(title: 'Team invite', center: true),
      body: body,
    );
  }

  Widget _open(BuildContext context, InviteLink i, Widget home) {
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Avatar(name: i.orgName, url: i.orgLogo, size: 48, square: true),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text('${i.orgName} invited you to join as ${i.roleLabel}', style: context.text.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                i.role == 'member'
                    ? 'You will help run events, check payments and sell at the desk.'
                    : 'You will be able to scan tickets at the gate on event day.',
                style: muted,
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : () => _accept(i),
                  child: Text(_busy ? 'Joining…' : 'Accept invite'),
                ),
              ),
              const SizedBox(height: 6),
              Text('Not for you? Just leave it. The invite ends on its own.', style: muted),
            ],
          ),
        ),
        const SizedBox(height: 8),
        home,
      ],
    );
  }
}
