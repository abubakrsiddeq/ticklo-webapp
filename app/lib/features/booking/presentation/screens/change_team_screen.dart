import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/booking/data/teams_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/team_entry.dart';
import 'package:ticklo/features/booking/domain/team_form.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/booking/presentation/widgets/members_editor.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// D-064: the lead changes members until the competition starts, or withdraws.
class ChangeTeamScreen extends ConsumerStatefulWidget {
  const ChangeTeamScreen({super.key, required this.registrationId});
  final String registrationId;

  @override
  ConsumerState<ChangeTeamScreen> createState() => _ChangeTeamScreenState();
}

class _ChangeTeamScreenState extends ConsumerState<ChangeTeamScreen> {
  final _teamName = TextEditingController();
  List<Answers>? _members;
  Answers _team = const {};
  TeamForm? _form;
  bool _busy = false;
  String? _error;
  Map<String, String> _errors = const {};

  @override
  void dispose() {
    _teamName.dispose();
    super.dispose();
  }

  Future<void> _load(TeamEntry entry) async {
    final stored = await ref.read(teamsRepositoryProvider).stored(entry.id);
    final page = await ref.read(eventPageProvider(entry.eventId).future);
    final s = page?.sessions.where((x) => x.id == entry.sessionId).firstOrNull;
    if (!mounted || stored == null || s == null) return;
    setState(() {
      _form = TeamForm.fromJson(s.form);
      _teamName.text = stored.teamName;
      _members = [for (final m in stored.members) memberToAnswers(m)];
      _team = {
        for (final e in stored.answers.entries)
          if (e.value != null) e.key: e.value is List ? (e.value as List).cast<String>() : '${e.value}',
      };
    });
  }

  Future<void> _save(TeamEntry entry) async {
    final form = _form!;
    final errs = checkTeam(form, _members!, _team, entry.memberCount > 1 ? _teamName.text : null);
    setState(() {
      _errors = errs;
      _error = errs.isEmpty ? null : 'Please fill in the highlighted fields.';
    });
    if (errs.isNotEmpty) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(teamsRepositoryProvider)
          .update(
            registrationId: entry.id,
            teamName: _teamName.text.trim(),
            members: [for (final m in _members!) memberPayload(form.member, m)],
            answers: answersPayload(form.team, _team),
          );
      ref
        ..invalidate(myTeamsProvider)
        ..invalidate(myTicketsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Team saved.')));
      context.pop();
    } on BookingFailure catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _withdraw(TeamEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Withdraw from the competition?'),
        content: Text('${entry.teamName} gives up its place in ${entry.sessionName}. This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Keep my place')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(c).colorScheme.error),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Withdraw'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref.read(teamsRepositoryProvider).withdraw(entry.id);
      ref.invalidate(myTeamsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Registration withdrawn.')));
      context.pop();
    } on BookingFailure catch (e) {
      setState(() => _error = e.websiteOutdated ? 'Withdrawing in the app is not ready yet.' : e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final entries = ref.watch(myTeamsProvider);
    final entry = entries.value?.where((e) => e.id == widget.registrationId).firstOrNull;
    if (entries.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (entry == null) {
      return const Scaffold(
        appBar: TAppBar(title: 'Change members'),
        body: MessageView(icon: Icons.search_off_rounded, title: 'Registration not found'),
      );
    }
    if (_members == null) {
      _load(entry);
      return Scaffold(
        appBar: TAppBar(title: 'Change members', subtitle: entry.sessionName),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final now = DateTime.now();
    final canChange = entry.canChange(now);
    final paid = entry.orderStatus == 'approved' || entry.orderStatus == 'under_review';
    return Scaffold(
      appBar: TAppBar(title: 'Change members', subtitle: entry.sessionName),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          InfoBanner(
            icon: Icons.edit_note_rounded,
            title: canChange ? 'You can change members until the competition starts' : 'The competition has started',
            body: paid ? 'The number of members is fixed after paying; names and details can still change.' : null,
          ),
          const SizedBox(height: 14),
          if (entry.memberCount > 1 || _members!.length > 1) ...[
            const FieldLabel('Team name'),
            TextField(
              controller: _teamName,
              decoration: InputDecoration(errorText: _errors['team']),
            ),
            const SizedBox(height: 14),
          ],
          MembersEditor(
            form: _form!,
            members: _members!,
            errors: _errors,
            min: paid ? _members!.length : 1,
            max: paid ? _members!.length : 20,
            onChanged: (m) => setState(() => _members = m),
          ),
          if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
          const SizedBox(height: 24),
          if (entry.canWithdraw(now)) ...[
            const Divider(),
            const SizedBox(height: 12),
            Row(
              children: [
                const Pill('Danger zone', tone: PillTone.danger, dense: true),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: context.colors.error),
                  onPressed: _busy ? null : () => _withdraw(entry),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Withdraw from competition'),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: canChange
          ? BottomActionBar(
              child: FilledButton(onPressed: _busy ? null : () => _save(entry), child: const Text('Save team')),
            )
          : null,
    );
  }
}
