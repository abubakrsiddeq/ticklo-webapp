import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_directory_screen.dart' show UserStatePill;
import 'package:ticklo/features/admin/presentation/screens/admin_orders_screen.dart' show AdminOrderTile;
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

const _roles = ['owner', 'member', 'scanner'];

/// ADM-06 One user (design 118, D-037): profile, login help, admin access,
/// suspension, deletion, society roles and their orders.
class AdminUserScreen extends ConsumerWidget {
  const AdminUserScreen({super.key, required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminGate(
    title: 'User',
    builder: (context) {
      final async = ref.watch(adminUserProvider(userId));
      return Scaffold(
        appBar: TAppBar(title: async.value?.user.display ?? 'User', center: true),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminUserProvider(userId));
            await ref.read(adminUserProvider(userId).future);
          },
          builder: (d) => d == null
              ? const MessageView(
                  icon: Icons.person_off_outlined,
                  title: 'Account not found',
                  body: 'It may have been deleted for good.',
                )
              : _UserBody(detail: d),
        ),
      );
    },
  );
}

class _UserBody extends ConsumerWidget {
  const _UserBody({required this.detail});
  final AdminUserDetail detail;

  List<ProviderOrFamily> get _refresh => [adminUserProvider(detail.user.id), adminUsersProvider, adminHomeProvider];

  Future<void> _confirmRun(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String body,
    required String yes,
    required String action,
    required List<Object?> args,
    bool danger = false,
  }) async {
    if (await adminConfirm(context, title: title, body: body, yes: yes, danger: danger) && context.mounted) {
      await runAdminAction(context, ref, action, args, refresh: _refresh);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detail;
    final u = d.user;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final deleted = u.deletedAt != null;
    final s = const Size(0, 40);
    final name = u.display;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: context.text.titleLarge),
              Text(
                [?u.email, if (u.phone != null) formatPhone(u.phone)].join(' · '),
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  UserStatePill(state: u.state),
                  if (u.isAdmin) const Pill('TickLO admin', dense: true, tone: PillTone.night),
                  if (d.isMe) const Pill('You', dense: true, tone: PillTone.info),
                ],
              ),
              const SizedBox(height: 10),
              InfoLine('Joined', formatDate(u.createdAt)),
              InfoLine('Tickets', '${d.ticketCount}'),
              if (u.suspended && u.suspendedReason != null) InfoLine('Suspended for', u.suspendedReason!),
              if (u.deletionRequestedAt != null && !deleted)
                InfoLine('Asked to delete', formatShortDateTime(u.deletionRequestedAt!)),
              if (deleted) InfoLine('Deleted', formatShortDateTime(u.deletedAt!)),
            ],
          ),
        ),
        if (!deleted) ...[
          const AdminSection('Account'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () => showAdminSheet<void>(context, _ProfileSheet(detail: d, refresh: _refresh)),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit profile'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () => _confirmRun(
                  context,
                  ref,
                  title: 'Send a password reset link?',
                  body: 'An email goes to ${u.email ?? 'their address'} with a link to set a new password.',
                  yes: 'Send link',
                  action: 'admin.passwordReset',
                  args: [u.id],
                ),
                icon: const Icon(Icons.lock_reset, size: 18),
                label: const Text('Password reset'),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () => _confirmRun(
                  context,
                  ref,
                  title: 'Sign out of every device?',
                  body: 'They have to log in again everywhere (within an hour at most).',
                  yes: 'Sign out',
                  action: 'admin.signOutUser',
                  args: [u.id],
                ),
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Sign out everywhere'),
              ),
              if (!d.isMe) ...[
                if (u.isAdmin)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: s, foregroundColor: context.tokens.danger),
                    onPressed: () => _confirmRun(
                      context,
                      ref,
                      title: 'Remove admin access from $name?',
                      body: 'They lose access to the admin panel.',
                      yes: 'Remove admin',
                      danger: true,
                      action: 'admin.setPlatformAdmin',
                      args: [u.id, false],
                    ),
                    child: const Text('Remove admin'),
                  )
                else
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: s),
                    onPressed: () => _confirmRun(
                      context,
                      ref,
                      title: 'Make $name a TickLO admin?',
                      body:
                          'Admins can approve societies and events, see all orders and payment proofs, '
                          'suspend users and change roles.',
                      yes: 'Make admin',
                      action: 'admin.setPlatformAdmin',
                      args: [u.id, true],
                    ),
                    child: const Text('Make admin'),
                  ),
                if (u.suspended)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: s),
                    onPressed: () => _confirmRun(
                      context,
                      ref,
                      title: "Restore $name's account?",
                      body: 'They can log in and use TickLO again.',
                      yes: 'Restore',
                      action: 'admin.setUserSuspended',
                      args: [u.id, false],
                    ),
                    child: const Text('Restore'),
                  )
                else
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: s, foregroundColor: context.tokens.danger),
                    onPressed: () => askReason(
                      context,
                      ref,
                      title: 'Suspend $name?',
                      body: 'They are logged out and cannot log in, buy tickets or run a society until you restore them.',
                      submitLabel: 'Suspend',
                      destructive: true,
                      action: 'admin.setUserSuspended',
                      args: (v) => [u.id, true, v.reason],
                      refresh: _refresh,
                    ),
                    child: const Text('Suspend'),
                  ),
              ],
            ],
          ),
        ],
        const AdminSection('Society roles'),
        if (d.memberships.isEmpty)
          Text('Not in any society.', style: muted)
        else
          TCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Column(
              children: [
                for (final (i, m) in d.memberships.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _RoleRow(userId: u.id, membership: m, refresh: _refresh, canEdit: !deleted),
                ],
              ],
            ),
          ),
        if (!deleted) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: d.orgsToAdd.isEmpty
                  ? null
                  : () => showAdminSheet<void>(context, _AddToSociety(detail: d, refresh: _refresh)),
              icon: const Icon(Icons.group_add_outlined, size: 18),
              label: Text(d.orgsToAdd.isEmpty ? 'Already in every society' : 'Add to a society'),
            ),
          ),
        ],
        AdminSection('Orders (${d.orders.length}${d.orders.length == 20 ? '+' : ''})'),
        if (d.orders.isEmpty)
          Text('No orders.', style: muted)
        else
          for (final o in d.orders) ...[AdminOrderTile(order: o), const SizedBox(height: 10)],
        if (!deleted && !d.isMe) ...[
          const AdminSection('Danger zone'),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: context.tokens.danger),
            onPressed: () => askReason(
              context,
              ref,
              title: "Delete $name's account?",
              body: d.hasRecords
                  ? 'They have orders or tickets, so those records stay for the societies (shown as "Deleted user"). '
                        'Their name, email, phone and login are removed and they are taken out of every team.'
                  : 'The account is deleted for good. This cannot be undone.',
              placeholder: 'e.g. Asked to delete their account by email',
              confirmWord: 'DELETE',
              submitLabel: 'Delete account',
              destructive: true,
              action: 'admin.deleteUser',
              args: (v) => [
                u.id,
                {'reason': v.reason, 'confirm': v.confirm},
              ],
              refresh: _refresh,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Delete account'),
          ),
        ],
      ],
    );
  }
}

class _RoleRow extends ConsumerWidget {
  const _RoleRow({required this.userId, required this.membership, required this.refresh, required this.canEdit});
  final String userId;
  final Membership membership;
  final List<ProviderOrFamily> refresh;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = membership;
    final owner = m.role == 'owner';
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final refreshAll = [...refresh, adminSocietyProvider(m.orgId)];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.orgName, style: context.text.titleSmall),
                Text(
                  [
                    roleName(m.role),
                    if (m.orgDeleted) 'society deleted' else if (m.orgStatus != 'approved') m.orgStatus ?? '',
                    if (m.since != null) 'since ${formatDate(m.since!)}',
                  ].where((x) => x.isNotEmpty).join(' · '),
                  style: muted,
                ),
              ],
            ),
          ),
          if (canEdit && !m.orgDeleted)
            PopupMenuButton<String>(
              tooltip: owner ? 'Make someone else the owner to change this' : 'Change role',
              enabled: !owner,
              onSelected: (v) async {
                if (v == 'remove') {
                  if (await adminConfirm(
                        context,
                        title: 'Remove from ${m.orgName}?',
                        body: "They lose access to this society's dashboard and event day screens.",
                        yes: 'Remove',
                        danger: true,
                      ) &&
                      context.mounted) {
                    await runAdminAction(context, ref, 'admin.removeOrgMember', [m.orgId, userId], refresh: refreshAll);
                  }
                  return;
                }
                if (v == 'owner' &&
                    !await adminConfirm(
                      context,
                      title: 'Make them the owner?',
                      body: 'They become the owner of ${m.orgName}. The current owner becomes a member.',
                      yes: 'Make owner',
                    )) {
                  return;
                }
                if (context.mounted) {
                  await runAdminAction(context, ref, 'admin.setOrgRole', [m.orgId, userId, v], refresh: refreshAll);
                }
              },
              itemBuilder: (_) => [
                for (final r in _roles)
                  if (r != m.role) PopupMenuItem(value: r, child: Text('Make ${roleName(r).toLowerCase()}')),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'remove', child: Text('Remove from society')),
              ],
              icon: Icon(owner ? Icons.lock_outline : Icons.more_vert),
            ),
        ],
      ),
    );
  }
}

class _AddToSociety extends ConsumerStatefulWidget {
  const _AddToSociety({required this.detail, required this.refresh});
  final AdminUserDetail detail;
  final List<ProviderOrFamily> refresh;

  @override
  ConsumerState<_AddToSociety> createState() => _AddToSocietyState();
}

class _AddToSocietyState extends ConsumerState<_AddToSociety> {
  String? _org;
  String _role = 'member';
  bool _busy = false;

  Future<void> _add() async {
    final org = _org;
    if (org == null) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await runAdminAction(
      context,
      ref,
      'admin.setOrgRole',
      [org, widget.detail.user.id, _role],
      refresh: [...widget.refresh, adminSocietyProvider(org)],
    );
    if (ok) {
      nav.pop();
    } else if (mounted) {
      setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Add to a society', style: context.text.titleLarge),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        initialValue: _org,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Society'),
        items: [
          for (final o in widget.detail.orgsToAdd)
            DropdownMenuItem(value: o.id, child: Text(o.name, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _org = v),
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _role,
        decoration: const InputDecoration(labelText: 'Role'),
        items: [for (final r in _roles) DropdownMenuItem(value: r, child: Text(roleName(r)))],
        onChanged: (v) => setState(() => _role = v ?? 'member'),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy || _org == null ? null : _add,
        child: Text(_busy ? 'Adding...' : 'Add'),
      ),
    ],
  );
}

class _ProfileSheet extends ConsumerStatefulWidget {
  const _ProfileSheet({required this.detail, required this.refresh});
  final AdminUserDetail detail;
  final List<ProviderOrFamily> refresh;

  @override
  ConsumerState<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends ConsumerState<_ProfileSheet> {
  late final _name = TextEditingController(text: widget.detail.user.name ?? '');
  late final _email = TextEditingController(text: widget.detail.user.email ?? '');
  late final _phone = TextEditingController(text: widget.detail.user.phone ?? '');
  late String _uni = widget.detail.universities.any((u) => u.id == widget.detail.universityId)
      ? widget.detail.universityId!
      : '';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final email = _email.text.trim();
    final phone = _phone.text.trim();
    setState(() {
      _errors = {
        if (name.length < 2) 'fullName': 'Name is required',
        if (!email.contains('@')) 'email': 'Enter an email',
        if (phone.isNotEmpty && normalizePhone(phone) == null) 'phone': 'Enter a Pakistani mobile number, e.g. 0300 1234567',
      };
      _error = null;
    });
    if (_errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    try {
      await runAdminAction(
        context,
        ref,
        'admin.updateUser',
        [
          widget.detail.user.id,
          {'fullName': name, 'email': email, 'phone': phone, 'universityId': _uni},
        ],
        refresh: widget.refresh,
        throwFailure: true,
      );
      nav.pop();
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Edit profile', style: context.text.titleLarge),
      const SizedBox(height: 6),
      Text(
        'Changing the email changes the login email right away (no confirmation email).',
        style: context.text.bodyMedium,
      ),
      const SizedBox(height: 14),
      if (_error != null) ...[
        Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        const SizedBox(height: 8),
      ],
      LabeledField(
        label: 'Full name',
        controller: _name,
        error: _errors['fullName'],
        capitalization: TextCapitalization.words,
      ),
      LabeledField(
        label: 'Email (login)',
        controller: _email,
        error: _errors['email'],
        keyboard: TextInputType.emailAddress,
      ),
      LabeledField(
        label: 'Mobile',
        controller: _phone,
        error: _errors['phone'],
        hint: pkPhoneHint,
        keyboard: TextInputType.phone,
      ),
      DropdownButtonFormField<String>(
        initialValue: _uni,
        isExpanded: true,
        decoration: InputDecoration(labelText: 'University', errorText: _errors['universityId']),
        items: [
          const DropdownMenuItem(value: '', child: Text('No university')),
          for (final u in widget.detail.universities)
            DropdownMenuItem(value: u.id, child: Text(u.label, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _uni = v ?? ''),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save')),
    ],
  );
}
