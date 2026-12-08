import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/config/app_info.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/widgets/chip_tabs.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/admin/data/admin_repository.dart';
import 'package:ticklo/features/admin/domain/admin_logic.dart';
import 'package:ticklo/features/admin/presentation/admin_widgets.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// The More sections and the words links use for them (?section=).
enum MoreSection {
  banner('Banner', {'banner', 'settings'}),
  universities('Universities', {'universities'}),
  ambassadors('Ambassadors', {'ambassadors'}),
  decisions('Decisions', {'decisions'}),
  emails('Email logs', {'emails', 'logs'});

  const MoreSection(this.label, this.keys);
  final String label;
  final Set<String> keys;

  static MoreSection of(String? key) => values.firstWhere((s) => s.keys.contains(key), orElse: () => banner);
}

/// ADM-07 / ADM-08 Admin more (design 119): the announcement banner,
/// university requests, campus ambassadors, the decisions log and email logs.
class AdminMoreScreen extends StatefulWidget {
  const AdminMoreScreen({super.key, this.section});
  final String? section;

  @override
  State<AdminMoreScreen> createState() => _AdminMoreScreenState();
}

class _AdminMoreScreenState extends State<AdminMoreScreen> {
  late MoreSection _section = MoreSection.of(widget.section);

  @override
  Widget build(BuildContext context) => AdminGate(
    title: 'Admin more',
    builder: (context) => Scaffold(
      appBar: const TAppBar(title: 'Admin more', subtitle: 'Universities, logs & banner', center: true),
      body: Column(
        children: [
          const SizedBox(height: 8),
          ChipTabs(
            tabs: [for (final s in MoreSection.values) ChipTab(s.label)],
            selected: _section.index,
            onChanged: (i) => setState(() => _section = MoreSection.values[i]),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: switch (_section) {
              MoreSection.banner => const _Banner(),
              MoreSection.universities => const _Universities(),
              MoreSection.ambassadors => const _Ambassadors(),
              MoreSection.decisions => const _Decisions(),
              MoreSection.emails => const _Emails(),
            },
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Banner
// ---------------------------------------------------------------------------

class _Banner extends ConsumerWidget {
  const _Banner();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminBody(
    value: ref.watch(adminSettingsProvider),
    onRefresh: () async {
      ref.invalidate(adminSettingsProvider);
      await ref.read(adminSettingsProvider.future);
    },
    builder: (s) => _BannerForm(key: ValueKey(s.updatedAt), settings: s),
  );
}

class _BannerForm extends ConsumerStatefulWidget {
  const _BannerForm({super.key, required this.settings});
  final SiteSettings settings;

  @override
  ConsumerState<_BannerForm> createState() => _BannerFormState();
}

class _BannerFormState extends ConsumerState<_BannerForm> {
  late final _text = TextEditingController(text: widget.settings.announcement);
  late String _tone = widget.settings.tone;
  late bool _active = widget.settings.active;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final t = _text.text.trim();
    if (_active && t.isEmpty) {
      setState(() => _error = 'Write the announcement first.');
      return;
    }
    if (t.length > 300) {
      setState(() => _error = 'Keep it under 300 characters');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await runAdminAction(
        context,
        ref,
        'admin.saveSettings',
        [
          {'announcement': t, 'tone': _tone, 'active': _active},
        ],
        refresh: [adminSettingsProvider],
        throwFailure: true,
      );
    } on ActionFailure catch (x) {
      setState(() => _error = x.fieldErrors['announcement'] ?? x.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final warn = _tone == 'warning';
    final t = context.tokens;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
      children: [
        Text(
          'A short line at the top of every page of the website and the app, e.g. planned downtime.',
          style: muted,
        ),
        const SizedBox(height: 12),
        if (_text.text.trim().isNotEmpty)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: warn ? t.warningContainer : context.colors.secondaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  warn ? Icons.warning_amber_rounded : Icons.info_outline,
                  size: 18,
                  color: warn ? t.warning : context.colors.onSecondaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(child: Text(_text.text.trim(), style: context.text.bodySmall)),
              ],
            ),
          ),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          maxLength: 300,
          maxLines: 3,
          minLines: 2,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Announcement',
            hintText: 'e.g. TickLO will be down for maintenance tonight from 2 to 4 AM.',
            errorText: _error,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 8),
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'info', label: Text('Info'), icon: Icon(Icons.info_outline)),
            ButtonSegment(value: 'warning', label: Text('Warning'), icon: Icon(Icons.warning_amber_rounded)),
          ],
          selected: {_tone},
          onSelectionChanged: (v) => setState(() => _tone = v.first),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _active,
          onChanged: (v) => setState(() => _active = v),
          title: const Text('Show the banner'),
        ),
        const SizedBox(height: 8),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save')),
        if (s.updatedAt != null) ...[
          const SizedBox(height: 10),
          Text('Last changed ${formatShortDateTime(s.updatedAt!)}${s.updatedBy == null ? '' : ' by ${s.updatedBy}'}', style: muted),
        ],
        const AdminSection('Mobile app'),
        _AppGateForm(settings: s),
      ],
    );
  }
}

/// D-142: "Update required" below a build number, and "Quick maintenance".
class _AppGateForm extends ConsumerStatefulWidget {
  const _AppGateForm({required this.settings});
  final SiteSettings settings;

  @override
  ConsumerState<_AppGateForm> createState() => _AppGateFormState();
}

class _AppGateFormState extends ConsumerState<_AppGateForm> {
  late final _build = TextEditingController(text: widget.settings.appMinBuild?.toString() ?? '');
  late final _message = TextEditingController(text: widget.settings.appMaintenance ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _build.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final raw = _build.text.trim();
    final build = raw.isEmpty ? null : int.tryParse(raw);
    if (raw.isNotEmpty && (build == null || build < 0)) {
      setState(() => _error = 'Enter a build number, or leave it empty.');
      return;
    }
    final message = _message.text.trim();
    if (message.isNotEmpty &&
        !await adminConfirm(
          context,
          title: 'Turn on maintenance?',
          body: 'Everyone except TickLO admins sees the maintenance screen in the app until you clear the message.',
          yes: 'Turn on',
          danger: true,
        )) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(adminRepositoryProvider).saveAppGate(minBuild: build, maintenance: message.isEmpty ? null : message);
      ref.invalidate(adminSettingsProvider);
      messenger.showSnackBar(const SnackBar(content: Text('App settings saved.')));
    } on Object catch (e) {
      setState(() => _error = actionError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Only the app reads these. This phone runs TickLO ${AppInfo.version} (build ${AppInfo.build}).',
          style: muted,
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        LabeledField(
          label: 'Minimum build',
          controller: _build,
          hint: 'Empty: every build works',
          helper: 'Phones below this build see "Update required".',
          keyboard: TextInputType.number,
        ),
        LabeledField(
          label: 'Maintenance message',
          controller: _message,
          hint: 'e.g. TickLO is updating for a few minutes.',
          helper: 'While set, the app shows "Quick maintenance". Clear it to turn it off.',
          maxLines: 3,
          capitalization: TextCapitalization.sentences,
        ),
        FilledButton.tonal(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Save app settings')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Universities
// ---------------------------------------------------------------------------

class _Universities extends ConsumerWidget {
  const _Universities();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminBody(
    value: ref.watch(adminUniversitiesProvider),
    onRefresh: () async {
      ref.invalidate(adminUniversitiesProvider);
      await ref.read(adminUniversitiesProvider.future);
    },
    builder: (u) {
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          AdminSection(
            'University requests (${u.requests.length})',
            trailing: Pill('${u.approved.length} active', dense: true, tone: PillTone.success),
          ),
          Text(
            'Typed by students or societies under "Other". Check that it is a real university, fix the spelling '
            'and approve, or merge it into one already in the list. Until then it is hidden from public pages.',
            style: muted,
          ),
          const SizedBox(height: 12),
          if (u.requests.isEmpty)
            Text('No new requests.', style: muted)
          else
            for (final r in u.requests) ...[_RequestCard(request: r, approved: u.approved), const SizedBox(height: 10)],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            onPressed: () => showAdminSheet<void>(context, const _UniversitySheet()),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Add a university'),
          ),
        ],
      );
    },
  );
}

class _RequestCard extends ConsumerWidget {
  const _RequestCard({required this.request, required this.approved});
  final UniversityRequest request;
  final List<({String id, String label})> approved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = request;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    final linked = r.students + r.societies;
    final s = const Size(0, 40);
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${r.name}${r.shortName?.isNotEmpty == true ? ' (${r.shortName})' : ''}',
            style: context.text.titleSmall,
          ),
          Text(
            [
              r.city ?? 'No city',
              if (r.requester != null) 'Requested by ${r.requester}',
              formatShortDateTime(r.createdAt),
            ].join(' · '),
            style: muted,
          ),
          Text(
            '${r.students} student${r.students == 1 ? '' : 's'} · ${r.societies} societ${r.societies == 1 ? 'y' : 'ies'} picked it'
            '${r.emailDomain?.isNotEmpty == true ? ' · @${r.emailDomain}' : ''}',
            style: muted,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: s),
                onPressed: () => showAdminSheet<void>(context, _UniversitySheet(request: r)),
                child: const Text('Approve'),
              ),
              if (approved.isNotEmpty)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: s),
                  onPressed: () => showAdminSheet<void>(context, _MergeSheet(request: r, approved: approved)),
                  child: const Text('Merge'),
                ),
              TextButton(
                style: TextButton.styleFrom(minimumSize: s, foregroundColor: context.tokens.danger),
                onPressed: () async {
                  if (await adminConfirm(
                        context,
                        title: 'Reject ${r.name}?',
                        body: linked > 0
                            ? '$linked profile(s)/societies picked it. They keep working, without a university, and can choose again.'
                            : 'It will be removed.',
                        yes: 'Reject',
                        danger: true,
                      ) &&
                      context.mounted) {
                    await runAdminAction(
                      context,
                      ref,
                      'admin.deleteUniversity',
                      [r.id],
                      refresh: [adminUniversitiesProvider, adminApprovalsProvider],
                    );
                  }
                },
                child: const Text('Reject'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Approve a request (with its spelling fixed) or add a new university.
class _UniversitySheet extends ConsumerStatefulWidget {
  const _UniversitySheet({this.request});
  final UniversityRequest? request;

  @override
  ConsumerState<_UniversitySheet> createState() => _UniversitySheetState();
}

class _UniversitySheetState extends ConsumerState<_UniversitySheet> {
  late final _name = TextEditingController(text: widget.request?.name ?? '');
  late final _short = TextEditingController(text: widget.request?.shortName ?? '');
  late final _city = TextEditingController(text: widget.request?.city ?? '');
  late final _domain = TextEditingController(text: widget.request?.emailDomain ?? '');
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    _city.dispose();
    _domain.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = {
      'name': _name.text.trim(),
      'short_name': _short.text.trim(),
      'city': _city.text.trim(),
      'email_domain': _domain.text.trim().toLowerCase(),
    };
    final domain = v['email_domain']!;
    setState(() {
      _errors = {
        if (v['name']!.length < 2) 'name': 'Name is required',
        if (v['city']!.length < 2) 'city': 'City is required',
        if (domain.isNotEmpty && !RegExp(r'^[a-z0-9.-]+\.[a-z]{2,}$').hasMatch(domain))
          'email_domain': 'Enter a domain like lums.edu.pk',
      };
      _error = null;
    });
    if (_errors.isNotEmpty) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final r = widget.request;
    try {
      await runAdminAction(
        context,
        ref,
        r == null ? 'admin.saveUniversity' : 'admin.approveUniversity',
        [r?.id, v],
        refresh: [adminUniversitiesProvider, adminApprovalsProvider],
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
      Text(widget.request == null ? 'Add a university' : 'Approve ${widget.request!.name}', style: context.text.titleLarge),
      const SizedBox(height: 6),
      Text(
        widget.request == null
            ? 'It shows in the university list for students and societies.'
            : 'Fix the spelling first. Everyone who picked it keeps it.',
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
        error: _errors['name'],
        capitalization: TextCapitalization.words,
      ),
      LabeledField(label: 'Short name', controller: _short, hint: 'LUMS', error: _errors['short_name']),
      LabeledField(
        label: 'City',
        controller: _city,
        error: _errors['city'],
        capitalization: TextCapitalization.words,
      ),
      LabeledField(
        label: 'Email domain (optional)',
        controller: _domain,
        hint: 'lums.edu.pk',
        error: _errors['email_domain'],
        keyboard: TextInputType.url,
      ),
      const SizedBox(height: 6),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Saving...' : (widget.request == null ? 'Add' : 'Approve')),
      ),
    ],
  );
}

class _MergeSheet extends ConsumerStatefulWidget {
  const _MergeSheet({required this.request, required this.approved});
  final UniversityRequest request;
  final List<({String id, String label})> approved;

  @override
  ConsumerState<_MergeSheet> createState() => _MergeSheetState();
}

class _MergeSheetState extends ConsumerState<_MergeSheet> {
  String? _into;
  bool _busy = false;

  Future<void> _merge() async {
    final into = _into;
    if (into == null) return;
    setState(() => _busy = true);
    final nav = Navigator.of(context);
    final ok = await runAdminAction(
      context,
      ref,
      'admin.mergeUniversity',
      [widget.request.id, into],
      refresh: [adminUniversitiesProvider, adminApprovalsProvider],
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
      Text('Merge ${widget.request.name}', style: context.text.titleLarge),
      const SizedBox(height: 6),
      Text(
        'Everyone who picked it moves to the university you choose, and the request is removed.',
        style: context.text.bodyMedium,
      ),
      const SizedBox(height: 14),
      DropdownButtonFormField<String>(
        initialValue: _into,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Merge into'),
        items: [
          for (final u in widget.approved)
            DropdownMenuItem(value: u.id, child: Text(u.label, overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (v) => setState(() => _into = v),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy || _into == null ? null : _merge,
        child: Text(_busy ? 'Merging...' : 'Merge'),
      ),
    ],
  );
}

// ---------------------------------------------------------------------------
// Campus ambassadors
// ---------------------------------------------------------------------------

class _Ambassadors extends ConsumerWidget {
  const _Ambassadors();

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminBody(
    value: ref.watch(adminCampusProvider),
    onRefresh: () async {
      ref.invalidate(adminCampusProvider);
      await ref.read(adminCampusProvider.future);
    },
    builder: (list) {
      final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
      final societies = list.fold(0, (t, c) => t + c.societies);
      final tickets = list.fold(0, (t, c) => t + c.paidTickets);
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          AdminSection(
            'Campus ambassadors (${list.length})',
            trailing: TextButton.icon(
              onPressed: () => showAdminSheet<void>(context, const _AddAmbassador()),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add'),
            ),
          ),
          Text(
            "TickLO's own ambassadors: who brought which societies, and what those societies did. "
            '$societies societies referred · $tickets paid tickets.',
            style: muted,
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Text('No campus ambassadors yet.', style: muted)
          else
            for (final c in list) ...[_AmbassadorCard(amb: c), const SizedBox(height: 10)],
        ],
      );
    },
  );
}

class _AmbassadorCard extends ConsumerWidget {
  const _AmbassadorCard({required this.amb});
  final CampusAmbassador amb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = amb;
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      onTap: () => context.push(AppRoutes.adminItem('users', c.userId)),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(c.code, style: context.text.titleSmall?.copyWith(fontFamily: 'monospace')),
                    const SizedBox(width: 8),
                    if (!c.active) const Pill('Off', dense: true),
                  ],
                ),
                Text([c.name ?? c.email ?? 'Account', ?c.university].join(' · '), style: context.text.bodyMedium),
                Text(
                  '${c.societies} societies referred (${c.approvedSocieties} approved) · '
                  '${c.publishedEvents} events · ${c.paidTickets} paid tickets',
                  style: muted,
                ),
              ],
            ),
          ),
          Switch(
            value: c.active,
            onChanged: (v) => runAdminAction(
              context,
              ref,
              'admin.saveCampusAmbassador',
              [
                {'userId': c.userId, 'code': c.code, 'universityId': c.universityId, 'active': v},
              ],
              refresh: [adminCampusProvider],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddAmbassador extends ConsumerStatefulWidget {
  const _AddAmbassador();

  @override
  ConsumerState<_AddAmbassador> createState() => _AddAmbassadorState();
}

class _AddAmbassadorState extends ConsumerState<_AddAmbassador> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  String _uni = '';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final email = _email.text.trim();
    final code = _code.text.trim().toUpperCase();
    setState(() {
      _errors = {
        if (!email.contains('@')) 'email': 'Enter the email of their TickLO account',
        if (code.isEmpty) 'code': 'Choose a code',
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
        'admin.saveCampusAmbassador',
        [
          {'email': email, 'code': code, 'universityId': _uni.isEmpty ? null : _uni, 'active': true},
        ],
        refresh: [adminCampusProvider],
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
  Widget build(BuildContext context) {
    final unis = ref.watch(adminUniversitiesProvider).value?.approved ?? const [];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add a campus ambassador', style: context.text.titleLarge),
        const SizedBox(height: 14),
        if (_error != null) ...[
          Text(_error!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          const SizedBox(height: 8),
        ],
        LabeledField(
          label: 'Email of their TickLO account',
          controller: _email,
          error: _errors['email'],
          keyboard: TextInputType.emailAddress,
        ),
        LabeledField(
          label: 'Code',
          controller: _code,
          hint: 'SANA',
          error: _errors['code'],
          mono: true,
          capitalization: TextCapitalization.characters,
        ),
        DropdownButtonFormField<String>(
          initialValue: _uni,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Campus'),
          items: [
            const DropdownMenuItem(value: '', child: Text('None')),
            for (final u in unis) DropdownMenuItem(value: u.id, child: Text(u.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => setState(() => _uni = v ?? ''),
        ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving...' : 'Add')),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Decisions log
// ---------------------------------------------------------------------------

class _Decisions extends ConsumerStatefulWidget {
  const _Decisions();

  @override
  ConsumerState<_Decisions> createState() => _DecisionsState();
}

class _DecisionsState extends ConsumerState<_Decisions> {
  DecisionsFilter _filter = DecisionsFilter.all;

  String? _link(AuditEntry a) => switch (a.targetType) {
    'organization' when a.targetId != null => AppRoutes.adminItem('societies', a.targetId!),
    'user' when a.targetId != null => AppRoutes.adminItem('users', a.targetId!),
    'order' when a.targetId != null => AppRoutes.adminItem('orders', a.targetId!),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final p = adminDecisionsProvider(_filter);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Column(
      children: [
        const SizedBox(height: 6),
        ChipTabs(
          tabs: [for (final f in DecisionsFilter.values) ChipTab(f.label)],
          selected: _filter.index,
          onChanged: (i) => setState(() => _filter = DecisionsFilter.values[i]),
        ),
        Expanded(
          child: AdminBody(
            value: ref.watch(p),
            onRefresh: () async {
              ref.invalidate(p);
              await ref.read(p.future);
            },
            builder: (rows) => rows.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [Text('No decisions yet.', style: muted)],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, i) {
                      final a = rows[i];
                      final link = _link(a);
                      final code = a.details['ref_code'];
                      final name =
                          a.details['name'] ?? a.details['org_name'] ?? a.details['event_name'] ?? (code == null ? null : 'TL-$code');
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        onTap: link == null ? null : () => context.push(link),
                        title: Text(
                          '${a.label}${name is String && name.isNotEmpty ? ': $name' : ''}',
                          style: context.text.titleSmall,
                        ),
                        subtitle: Text(
                          '${a.by} · ${formatShortDateTime(a.createdAt)}${a.reason == null ? '' : '\n${a.reason}'}',
                          style: muted,
                        ),
                        trailing: link == null ? null : const Icon(Icons.chevron_right),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Email logs
// ---------------------------------------------------------------------------

class _Emails extends ConsumerStatefulWidget {
  const _Emails();

  @override
  ConsumerState<_Emails> createState() => _EmailsState();
}

class _EmailsState extends ConsumerState<_Emails> {
  bool _failedOnly = false;

  @override
  Widget build(BuildContext context) {
    final p = adminEmailsProvider(_failedOnly);
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _failedOnly,
            onChanged: (v) => setState(() => _failedOnly = v),
            title: const Text('Failed only'),
            subtitle: Text('The last 100 emails', style: muted),
          ),
        ),
        Expanded(
          child: AdminBody(
            value: ref.watch(p),
            onRefresh: () async {
              ref.invalidate(p);
              await ref.read(p.future);
            },
            builder: (rows) => rows.isEmpty
                ? ListView(
                    padding: const EdgeInsets.all(20),
                    children: [Text(_failedOnly ? 'No failed emails.' : 'No emails yet.', style: muted)],
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) => _EmailRow(entry: rows[i]),
                  ),
          ),
        ),
      ],
    );
  }
}

class _EmailRow extends ConsumerWidget {
  const _EmailRow({required this.entry});
  final EmailLogEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final e = entry;
    final failed = e.status == 'failed';
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);
    return TCard(
      borderColor: failed ? context.tokens.danger.withValues(alpha: 0.35) : null,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.to, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(e.subject ?? e.template, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                Text('${e.template} · ${formatShortDateTime(e.createdAt)}', style: muted),
                if (failed && e.error != null)
                  Text(
                    e.error!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(color: context.tokens.danger),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (e.canResend)
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
              onPressed: () => runAdminAction(
                context,
                ref,
                'admin.resendEmail',
                [e.id],
                refresh: [adminEmailsProvider, adminHomeProvider],
              ),
              child: const Text('Send again'),
            )
          else
            Pill(failed ? 'Failed' : 'Sent', dense: true, tone: failed ? PillTone.danger : PillTone.success),
        ],
      ),
    );
  }
}
