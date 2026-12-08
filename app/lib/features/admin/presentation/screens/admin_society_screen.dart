import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/open_site.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_directory_screen.dart'
    show AdminEventCard, SocietyStatusPill;
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// ADM-06 One society (design 118, D-084): open its dashboard as owner,
/// suspend, lift, delete or bring back, edit its details, and see its team,
/// events, payment accounts and history.
class AdminSocietyScreen extends ConsumerWidget {
  const AdminSocietyScreen({super.key, required this.societyId});
  final String societyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminGate(
    title: 'Society',
    builder: (context) {
      final async = ref.watch(adminSocietyProvider(societyId));
      return Scaffold(
        appBar: TAppBar(title: async.value?.name ?? 'Society', center: true),
        body: AdminBody(
          value: async,
          onRefresh: () async {
            ref.invalidate(adminSocietyProvider(societyId));
            await ref.read(adminSocietyProvider(societyId).future);
          },
          builder: (d) => d == null
              ? const MessageView(
                  icon: Icons.domain_disabled_outlined,
                  title: 'Society not found',
                  body: 'It may have been deleted for good.',
                )
              : _SocietyBody(detail: d),
        ),
      );
    },
  );
}

class _SocietyBody extends ConsumerWidget {
  const _SocietyBody({required this.detail});
  final AdminSocietyDetail detail;

  List<ProviderOrFamily> get _refresh => [
    adminSocietyProvider(detail.id),
    adminSocietiesProvider,
    adminEventsProvider,
    adminHomeProvider,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detail;
    final now = DateTime.now();
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final s = const Size(0, 40);
    final upcoming = d.upcoming(now);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
      children: [
        TCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.name, style: context.text.titleLarge),
              Text(
                '${d.type == 'department' ? 'Department' : 'Society'} · ${d.university ?? 'No university'}',
                style: context.text.bodyMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  SocietyStatusPill(status: d.status, deleted: d.deleted),
                  if (!d.hasOwner && d.live) const Pill('No owner', dense: true, tone: PillTone.warning),
                ],
              ),
              const SizedBox(height: 10),
              InfoLine('Link', '/s/${d.slug}'),
              InfoLine('Created', formatDate(d.createdAt)),
              InfoLine('Events', '${d.events.length} · $upcoming upcoming'),
              if (d.suspendedAt != null && d.status == 'suspended')
                InfoLine(
                  'Suspended',
                  '${formatShortDateTime(d.suspendedAt!)}${d.suspendedReason == null ? '' : '\n${d.suspendedReason}'}',
                ),
              if (d.deletedAt != null)
                InfoLine(
                  'Deleted',
                  '${formatShortDateTime(d.deletedAt!)}${d.deletedReason == null ? '' : '\n${d.deletedReason}'}',
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (d.live)
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: s),
                onPressed: () => context.push(AppRoutes.orgHome(d.slug)),
                icon: const Icon(Icons.dashboard_outlined, size: 18),
                label: const Text('Open dashboard as owner'),
              ),
            if (d.live && d.status == 'approved')
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () => openSite('/s/${d.slug}'),
                child: const Text('Public page'),
              ),
            if (d.live)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () => showAdminSheet<void>(context, _EditSociety(detail: d, refresh: _refresh)),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
            if (d.live && (d.status == 'approved' || d.status == 'pending'))
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: s, foregroundColor: context.tokens.danger),
                onPressed: () => askReason(
                  context,
                  ref,
                  title: 'Suspend ${d.name}?',
                  body:
                      'Ticket sales stop and the society cannot create or change anything. Its public page and '
                      'events are hidden.\n\nTickets already sold still work at the gate. The owner is emailed '
                      'with your reason.',
                  hint: 'The owner sees this reason in the email and on their dashboard.',
                  placeholder: 'e.g. Payment accounts do not belong to the society',
                  checkboxLabel: upcoming > 0
                      ? 'Also cancel its $upcoming upcoming event${upcoming == 1 ? '' : 's'} (ticket holders are emailed)'
                      : null,
                  submitLabel: 'Suspend society',
                  destructive: true,
                  action: 'admin.suspendOrg',
                  args: (v) => [
                    d.id,
                    {'reason': v.reason, 'cancelEvents': v.checked},
                  ],
                  refresh: _refresh,
                ),
                child: const Text('Suspend'),
              ),
            if (d.deleted || d.status == 'suspended')
              OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: s),
                onPressed: () async {
                  if (await adminConfirm(
                        context,
                        title: d.deleted ? 'Bring back ${d.name}?' : 'Lift the suspension of ${d.name}?',
                        body: d.deleted
                            ? 'It shows on TickLO again and its team gets access back. Cancelled events stay cancelled.'
                            : 'Sales and changes are allowed again. The owner is emailed.',
                        yes: d.deleted ? 'Bring back' : 'Lift suspension',
                      ) &&
                      context.mounted) {
                    await runAdminAction(context, ref, 'admin.restoreOrg', [d.id], refresh: _refresh);
                  }
                },
                child: Text(d.deleted ? 'Bring back' : 'Lift suspension'),
              ),
          ],
        ),
        if (d.live) ...[
          const SizedBox(height: 8),
          Text(
            '"Open dashboard as owner" lets you change everything the society can: events, tickets, sessions, '
            'payments, team, printed tickets.',
            style: muted,
          ),
        ],
        AdminSection('Team (${d.members.length})'),
        if (d.members.isEmpty)
          Text('No members.', style: muted)
        else
          TCard(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              children: [
                for (final m in d.members)
                  ListTile(
                    onTap: () => context.push(AppRoutes.adminItem('users', m.userId)),
                    title: Text(m.name ?? m.email ?? 'Account', style: context.text.titleSmall),
                    subtitle: Text(
                      [
                        roleName(m.role),
                        ?m.email,
                        if (m.phone != null) formatPhone(m.phone),
                        if (m.suspended) 'suspended',
                      ].join(' · '),
                      style: muted,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                  ),
              ],
            ),
          ),
        AdminSection('Events (${d.events.length})'),
        if (d.events.isEmpty)
          Text('No events.', style: muted)
        else
          for (final e in d.events) ...[AdminEventCard(event: e, showOrg: false), const SizedBox(height: 10)],
        AdminSection('Payment accounts (${d.accounts.length})'),
        if (d.accounts.isEmpty)
          Text('No payment accounts added.', style: muted)
        else
          TCard(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              children: [
                for (final a in d.accounts)
                  SwitchListTile(
                    value: a.active,
                    onChanged: d.live
                        ? (v) => runAdminAction(context, ref, 'admin.setAccountActive', [a.id, v], refresh: _refresh)
                        : null,
                    title: Text(a.label, style: context.text.titleSmall),
                    subtitle: Text([?a.title, ?a.number].join(' · '), style: muted),
                  ),
              ],
            ),
          ),
        if (d.live) ...[
          const AdminSection('Danger zone'),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), foregroundColor: context.tokens.danger),
            onPressed: () => askReason(
              context,
              ref,
              title: 'Delete ${d.name}?',
              body: d.hasSales
                  ? 'This society has sold tickets, so its records are kept: orders, tickets and payments stay for '
                        'disputes.\n\nIt disappears from TickLO, its upcoming events are cancelled (ticket holders are '
                        'emailed) and its team loses access. You can bring it back later from the Deleted list.'
                  : 'This society never sold a ticket, so it is deleted for good with its events, team and payment '
                        'accounts. This cannot be undone.',
              placeholder: 'e.g. Duplicate of another society',
              confirmWord: d.name,
              confirmLabel: "Type the society's name \"${d.name}\" to confirm",
              submitLabel: d.hasSales ? 'Delete society' : 'Delete for good',
              destructive: true,
              action: 'admin.deleteOrg',
              args: (v) => [
                d.id,
                {'reason': v.reason, 'confirmName': v.confirm},
              ],
              refresh: _refresh,
            ),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Delete society'),
          ),
        ],
        const AdminSection('History'),
        if (d.log.isEmpty)
          Text('Nothing recorded yet.', style: muted)
        else
          for (final a in d.log)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '${formatShortDateTime(a.createdAt)} · ${a.label} · ${a.by}${a.reason == null ? '' : '\n${a.reason}'}',
                style: muted,
              ),
            ),
      ],
    );
  }
}

class _EditSociety extends ConsumerStatefulWidget {
  const _EditSociety({required this.detail, required this.refresh});
  final AdminSocietyDetail detail;
  final List<ProviderOrFamily> refresh;

  @override
  ConsumerState<_EditSociety> createState() => _EditSocietyState();
}

class _EditSocietyState extends ConsumerState<_EditSociety> {
  late final _name = TextEditingController(text: widget.detail.name);
  late final _slug = TextEditingController(text: widget.detail.slug);
  late String _uni = widget.detail.universities.any((u) => u.id == widget.detail.universityId)
      ? widget.detail.universityId!
      : '';
  late String _type = widget.detail.type == 'department' ? 'department' : 'society';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final slug = _slug.text.trim().toLowerCase();
    setState(() {
      _errors = {
        if (name.length < 2) 'name': 'Name is required',
        'slug': ?slugProblem(slug),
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
        'admin.updateOrg',
        [
          widget.detail.id,
          {'name': name, 'slug': slug, 'universityId': _uni, 'type': _type},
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
      Text('Edit society', style: context.text.titleLarge),
      const SizedBox(height: 6),
      Text(
        'Changing the link breaks old links to its page and events.',
        style: context.text.bodyMedium,
      ),
      const SizedBox(height: 14),
      if (_error != null) ...[
        Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
        const SizedBox(height: 8),
      ],
      LabeledField(
        label: 'Name',
        controller: _name,
        error: _errors['name'],
        capitalization: TextCapitalization.words,
      ),
      LabeledField(
        label: 'Link',
        controller: _slug,
        error: _errors['slug'],
        prefix: '/s/',
        helper: 'Small letters, numbers and dashes',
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
      const SizedBox(height: 12),
      SegmentedButton<String>(
        segments: const [
          ButtonSegment(value: 'society', label: Text('Society')),
          ButtonSegment(value: 'department', label: Text('Department')),
        ],
        selected: {_type},
        onSelectionChanged: (v) => setState(() => _type = v.first),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save')),
    ],
  );
}
