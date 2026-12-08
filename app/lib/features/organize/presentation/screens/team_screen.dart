import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/organize/data/event_hub_repository.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// ORG-03 / D-093 Team (design 110): invite by email, open invites, the
/// people and their roles, handing the society over and leaving it. The same
/// rules as the website: Members invite gate volunteers only; the owner adds
/// Members, changes roles, removes people and hands over.
class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key, required this.society});
  final String society;

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

/// What each role may do, in one line.
String roleBlurb(String role) => switch (role) {
  'owner' => 'Full access, payment accounts and handover',
  'member' => 'Events, payments, desk and gate',
  _ => 'Event day scanner and check-in only',
};

String roleName(String role) => switch (role) {
  'owner' => 'Owner',
  'member' => 'Member',
  _ => 'Gate volunteer',
};

class _TeamScreenState extends ConsumerState<TeamScreen> {
  bool _busy = false;

  Future<bool> _run(String name, List<Object?> args) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run(name, args);
      if (res.message != null) messenger.showSnackBar(SnackBar(content: Text(res.message!)));
      ref.invalidate(societyTeamProvider(widget.society));
      return true;
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(actionError(e))));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _confirm(String title, String body, String yes, {bool danger = true}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Not now')),
          TextButton(
            style: danger ? TextButton.styleFrom(foregroundColor: ctx.tokens.danger) : null,
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(yes),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _changeRole(SocietyTeam t, TeamPerson p) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Role for ${p.name}', style: ctx.text.titleLarge),
              const SizedBox(height: 12),
              for (final r in const ['member', 'scanner']) ...[
                TCard(
                  onTap: () => Navigator.pop(ctx, r),
                  borderColor: p.role == r ? ctx.colors.primary : null,
                  borderWidth: p.role == r ? 1.5 : 1,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(roleName(r), style: ctx.text.titleSmall),
                            Text(roleBlurb(r), style: ctx.text.bodySmall?.copyWith(color: ctx.colors.onSurfaceVariant)),
                          ],
                        ),
                      ),
                      if (p.role == r) Icon(Icons.check_circle, color: ctx.colors.primary),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked == null || picked == p.role) return;
    await _run('team.changeRole', [t.org.slug, p.userId, picked]);
  }

  Future<void> _remove(SocietyTeam t, TeamPerson p) async {
    final ok = await _confirm(
      'Remove ${p.name} from the team?',
      'They lose access to the dashboard and event day screens.',
      'Remove',
    );
    if (ok) await _run('team.remove', [t.org.slug, p.userId]);
  }

  Future<void> _leave(SocietyTeam t) async {
    final ok = await _confirm(
      'Leave ${t.org.name}?',
      'You lose access to this society straight away. Someone on the team can invite you again.',
      'Leave',
    );
    if (!ok || !mounted) return;
    final router = GoRouter.of(context);
    if (await _run('team.leave', [t.org.slug])) {
      ref.invalidate(myOrgsProvider);
      router.go(AppRoutes.organize);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(societyTeamProvider(widget.society));
    final t = async.value;
    if (t == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Team', center: true),
        body: async.hasError
            ? MessageView(
                icon: async.error is OrgNotAllowed ? Icons.lock_outline : Icons.error_outline,
                title: async.error is OrgNotAllowed ? 'Not allowed' : 'Could not load the team',
                body: async.error is OrgNotAllowed
                    ? 'Only the society Owner and Members can open this.'
                    : actionError(async.error!),
              )
            : const SingleChildScrollView(
                padding: EdgeInsets.all(20),
                physics: NeverScrollableScrollPhysics(),
                child: SkeletonList(tall: true),
              ),
      );
    }
    final me = ref.watch(currentUserProvider.select((u) => u?.id));
    final org = t.org;
    final owner = org.isOwner;
    // A TickLO admin acts as owner but changes the owner from the admin panel.
    final realOwner = owner && t.people.any((p) => p.userId == me && p.role == 'owner');
    final locked = org.isSuspended;
    final members = t.people.where((p) => p.role == 'member').toList();

    return Scaffold(
      appBar: TAppBar(
        title: 'Team',
        subtitle: org.name,
        center: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: Pill(org.roleLabel, tone: PillTone.brand, dense: true)),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(societyTeamProvider(widget.society));
          await ref.read(societyTeamProvider(widget.society).future);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            if (locked) ...[
              const InfoBanner(
                tone: PillTone.danger,
                icon: Icons.lock_outline,
                title: 'Locked while suspended',
                body: 'The team cannot be changed until TickLO restores the society.',
              ),
              const SizedBox(height: 14),
            ] else ...[
              _InviteCard(slug: org.slug, owner: owner, busy: _busy, run: _run),
              const SizedBox(height: 14),
            ],
            if (t.invites.isNotEmpty) ...[
              _Heading('Pending invites (${t.invites.length})'),
              TCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, inv) in t.invites.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _InviteRow(
                        invite: inv,
                        onRevoke: _busy || locked ? null : () => _run('team.revokeInvite', [org.slug, inv.id]),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            _Heading('People (${t.people.length})'),
            TCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Column(
                children: [
                  for (final (i, p) in t.people.indexed) ...[
                    if (i > 0) const Divider(height: 1),
                    _PersonRow(
                      person: p,
                      me: p.userId == me,
                      canManage: owner && !locked && p.role != 'owner',
                      busy: _busy,
                      onRole: () => _changeRole(t, p),
                      onRemove: () => _remove(t, p),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (realOwner && !locked)
              _Handover(team: t, members: members, busy: _busy, run: _run)
            else if (owner && !realOwner)
              Text(
                'As TickLO admin you change the owner from the admin panel (Users, Roles), without waiting for anyone to accept.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
            const SizedBox(height: 14),
            TCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Leave society', style: context.text.titleSmall),
                        Text(
                          owner
                              ? 'Owners must hand over the society before leaving.'
                              : 'Stepping down? You lose access straight away.',
                          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 42),
                      foregroundColor: context.tokens.danger,
                    ),
                    onPressed: owner || _busy ? null : () => _leave(t),
                    child: const Text('Leave'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 8),
    child: Text(text, style: context.text.titleMedium),
  );
}

typedef _Run = Future<bool> Function(String name, List<Object?> args);

/// Invite by email as a Member (owner only) or a gate volunteer.
class _InviteCard extends StatefulWidget {
  const _InviteCard({required this.slug, required this.owner, required this.busy, required this.run});
  final String slug;
  final bool owner;
  final bool busy;
  final _Run run;

  @override
  State<_InviteCard> createState() => _InviteCardState();
}

class _InviteCardState extends State<_InviteCard> {
  final _email = TextEditingController();
  late String _role = widget.owner ? 'member' : 'scanner';
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() => _error = 'Enter a valid email address');
      return;
    }
    setState(() => _error = null);
    FocusScope.of(context).unfocus();
    if (await widget.run('team.invite', [
      widget.slug,
      {'email': email, 'role': _role},
    ])) {
      _email.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Invite by email', style: context.text.titleMedium),
          const SizedBox(height: 4),
          Text(
            widget.owner
                ? 'Members run events, check payments and sell paper tickets. Gate volunteers only scan tickets at events you add them to.'
                : 'Members can invite gate volunteers. Need another Member? Ask the society owner.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'name@university.edu.pk',
              prefixIcon: const Icon(Icons.mail_outline),
              errorText: _error,
            ),
            onSubmitted: (_) => _send(),
          ),
          const SizedBox(height: 10),
          if (widget.owner)
            ChoiceRow<String>(
              options: const [('member', 'Member'), ('scanner', 'Gate volunteer')],
              value: _role,
              onChanged: (v) => setState(() => _role = v),
            )
          else
            const Align(
              alignment: Alignment.centerLeft,
              child: Pill('Gate volunteer', tone: PillTone.info),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: widget.busy ? null : _send,
            icon: const Icon(Icons.send_outlined, size: 18),
            label: const Text('Send invite'),
          ),
        ],
      ),
    );
  }
}

class _InviteRow extends StatelessWidget {
  const _InviteRow({required this.invite, required this.onRevoke});
  final OrgInvite invite;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final expired = invite.expired(DateTime.now());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(invite.email, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${roleName(invite.role)} · Sent ${formatShortDateTime(invite.createdAt)}',
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (expired) ...[
                      const SizedBox(width: 6),
                      const Pill('Expired', tone: PillTone.warning, dense: true),
                    ],
                  ],
                ),
              ],
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.tokens.danger),
            onPressed: onRevoke,
            child: const Text('Revoke'),
          ),
        ],
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.person,
    required this.me,
    required this.canManage,
    required this.busy,
    required this.onRole,
    required this.onRemove,
  });
  final TeamPerson person;
  final bool me;
  final bool canManage;
  final bool busy;
  final VoidCallback onRole;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final p = person;
    final tone = switch (p.role) {
      'owner' => PillTone.success,
      'member' => PillTone.brand,
      _ => PillTone.info,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Avatar(name: p.name, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${p.name}${me ? ' (You)' : ''}',
                      style: context.text.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      roleBlurb(p.role),
                      style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Pill(roleName(p.role), tone: tone, dense: true),
            ],
          ),
          if (canManage) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 52),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: busy ? null : onRole,
                    icon: const Icon(Icons.swap_horiz, size: 18),
                    label: const Text('Role'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: context.tokens.danger,
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: busy ? null : onRemove,
                    child: const Text('Remove'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// D-093: pick a Member, type the society name, send. The Member has 7 days
/// to accept; the owner can cancel any time.
class _Handover extends StatefulWidget {
  const _Handover({required this.team, required this.members, required this.busy, required this.run});
  final SocietyTeam team;
  final List<TeamPerson> members;
  final bool busy;
  final _Run run;

  @override
  State<_Handover> createState() => _HandoverState();
}

class _HandoverState extends State<_Handover> {
  String? _to;
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  static String _norm(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  @override
  Widget build(BuildContext context) {
    final org = widget.team.org;
    final open = widget.team.transfer;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium_outlined, color: context.tokens.warning),
              const SizedBox(width: 8),
              Expanded(child: Text('Hand over the society', style: context.text.titleMedium)),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Pick a Member to become the new Owner. They have 7 days to accept, and you can cancel any time. '
            'You stay in the team as a Member.',
            style: muted,
          ),
          const SizedBox(height: 12),
          if (open != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.tokens.warningContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Waiting for ${open.toName}', style: context.text.titleSmall),
                        Text(_daysLeft(open.expiresAt), style: muted),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: widget.busy ? null : () => widget.run('team.cancelTransfer', [org.slug, open.id]),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            )
          else if (widget.members.isEmpty)
            Text(
              'Only a Member can become the owner. Invite the next head as a Member first, or change a gate volunteer to Member above.',
              style: muted,
            )
          else ...[
            for (final m in widget.members)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: TCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onTap: () => setState(() => _to = m.userId),
                  borderColor: _to == m.userId ? context.colors.primary : null,
                  borderWidth: _to == m.userId ? 1.5 : 1,
                  child: Row(
                    children: [
                      Icon(
                        _to == m.userId ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: _to == m.userId ? context.colors.primary : context.colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text('${m.name} (Member)', style: context.text.bodyMedium)),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 4),
            LabeledField(
              label: 'Type "${org.name}" to confirm',
              controller: _confirm,
              onChanged: (_) => setState(() {}),
            ),
            FilledButton(
              onPressed: widget.busy || _to == null || _norm(_confirm.text) != _norm(org.name)
                  ? null
                  : () async {
                      if (await widget.run('team.requestTransfer', [org.slug, _to, _confirm.text.trim()])) {
                        _confirm.clear();
                        if (mounted) setState(() => _to = null);
                      }
                    },
              child: const Text('Send handover request'),
            ),
          ],
        ],
      ),
    );
  }

  static String _daysLeft(DateTime expires) {
    final hours = expires.difference(DateTime.now()).inHours;
    if (hours <= 0) return 'The request has ended';
    final days = (hours / 24).ceil();
    return days == 1 ? 'Less than a day left to accept' : '$days days left to accept';
  }
}
