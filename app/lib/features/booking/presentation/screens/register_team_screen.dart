import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/formatters.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/step_progress.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/booking/data/teams_repository.dart';
import 'package:ticklo/features/booking/domain/booking_failure.dart';
import 'package:ticklo/features/booking/domain/team_form.dart';
import 'package:ticklo/features/booking/domain/ticket_form.dart';
import 'package:ticklo/features/booking/presentation/widgets/form_field_input.dart';
import 'package:ticklo/features/booking/presentation/widgets/members_editor.dart';
import 'package:ticklo/features/events/data/event_page_repository.dart';
import 'package:ticklo/features/events/domain/festival_session.dart';
import 'package:ticklo/features/tickets/presentation/tickets_providers.dart';

/// FES-10 team registration in steps: members, questions, review. Pays at once
/// (60-minute hold) or applies when the competition shortlists.
class RegisterTeamScreen extends ConsumerWidget {
  const RegisterTeamScreen({super.key, required this.eventId, required this.sessionId});
  final String eventId;
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(eventPageProvider(eventId));
    final profile = ref.watch(profileProvider);
    if (page.isLoading || profile.isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final s = page.value?.sessions.where((x) => x.id == sessionId && x.isCompetition).firstOrNull;
    if (s == null) {
      return const Scaffold(
        appBar: TAppBar(title: 'Register'),
        body: MessageView(icon: Icons.search_off_rounded, title: 'Competition not found'),
      );
    }
    final p = profile.value;
    return _RegisterFlow(
      session: s,
      eventName: page.value!.event.name,
      leader: (name: p?.fullName ?? '', phone: p?.phone ?? '', email: p?.email ?? ''),
      profileIncomplete: p == null || !p.isComplete,
    );
  }
}

class _RegisterFlow extends ConsumerStatefulWidget {
  const _RegisterFlow({
    required this.session,
    required this.eventName,
    required this.leader,
    required this.profileIncomplete,
  });
  final FestivalSession session;
  final String eventName;
  final ({String name, String phone, String email}) leader;
  final bool profileIncomplete;

  @override
  ConsumerState<_RegisterFlow> createState() => _RegisterFlowState();
}

class _RegisterFlowState extends ConsumerState<_RegisterFlow> {
  late final TeamForm _form = TeamForm.fromJson(widget.session.form);
  late final _leaderAnswers = <String, Object>{
    if (widget.leader.name.isNotEmpty) 'name': widget.leader.name,
    if (widget.leader.phone.isNotEmpty) 'phone': formatPhone(widget.leader.phone),
    if (widget.leader.email.isNotEmpty) 'email': widget.leader.email,
  };
  late List<Answers> _members = [_leaderAnswers, for (var i = 1; i < widget.session.teamMin; i++) <String, Object>{}];
  Answers _team = const {};
  bool _leadPlays = true;
  final _teamName = TextEditingController();
  final _code = TextEditingController();
  late final _profileName = TextEditingController(text: widget.leader.name);
  late final _profilePhone = TextEditingController(text: formatPhone(widget.leader.phone));
  int _step = 0;
  bool _busy = false;
  String? _error;
  Map<String, String> _errors = const {};

  FestivalSession get _s => widget.session;
  bool get _solo => _s.teamMax <= 1;
  bool get _hasQuestions => _form.visibleTeam.isNotEmpty || (_s.feePaisa ?? 0) > 0 && !_s.needsApproval;
  int get _steps => _hasQuestions ? 3 : 2;
  int get _total => _s.feeMode == 'per_member' ? (_s.feePaisa ?? 0) * _members.length : (_s.feePaisa ?? 0);

  @override
  void dispose() {
    _teamName.dispose();
    _code.dispose();
    _profileName.dispose();
    _profilePhone.dispose();
    super.dispose();
  }

  void _next() {
    setState(() => _error = null);
    if (_step == 0) {
      final errs = checkTeam(_form, _members, const {}, _solo ? null : _teamName.text)
        ..removeWhere((k, _) => k.startsWith('t-'));
      if (widget.profileIncomplete) {
        final n = personNameProblem(_profileName.text);
        if (n != null) errs['p-name'] = n;
        if (normalizePhone(_profilePhone.text) == null) errs['p-phone'] = pkPhoneHint;
      }
      if (_members.length < _s.teamMin) errs['team'] = 'A team needs at least ${_s.teamMin} members';
      setState(() {
        _errors = errs;
        _error = errs.isEmpty
            ? null
            : (errs.values.any((v) => v.startsWith('Same '))
                  ? 'The same person is listed twice.'
                  : 'Please fill in the highlighted fields.');
      });
      if (errs.isEmpty) setState(() => _step = _hasQuestions ? 1 : 2);
      return;
    }
    if (_step == 1) {
      final errs = <String, String>{for (final e in checkAnswers(_form.team, _team).entries) 't-${e.key}': e.value};
      setState(() {
        _errors = errs;
        _error = errs.isEmpty ? null : 'Please fill in the highlighted fields.';
      });
      if (errs.isEmpty) setState(() => _step = 2);
      return;
    }
    _submit();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      final res = await ref
          .read(teamsRepositoryProvider)
          .register(
            sessionId: _s.id,
            teamName: _solo ? '' : _teamName.text.trim(),
            members: [for (final m in _members) memberPayload(_form.member, m)],
            answers: answersPayload(_form.team, _team),
            code: _code.text.trim().isEmpty ? null : _code.text.trim(),
            leader: widget.profileIncomplete
                ? (fullName: _profileName.text.trim(), phone: _profilePhone.text.trim())
                : null,
          );
      if (!mounted) return;
      ref
        ..invalidate(myTeamsProvider)
        ..invalidate(myTicketsProvider);
      if (res.orderId != null) {
        context.pushReplacement(AppRoutes.order(res.orderId!));
      } else {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Application sent. You will hear back from the society.')));
        context.go(AppRoutes.tickets);
      }
    } on BookingFailure catch (e) {
      setState(
        () => _error = e.websiteOutdated
            ? 'Registration in the app is not ready yet. Please use the TickLO website.'
            : e.message,
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _step == 0 ? 1 : (_step == 1 ? 2 : _steps);
    final titles = [_solo ? 'Your details' : 'Register a team', 'Registration questions', 'Review and submit'];
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step = _step == 2 && !_hasQuestions ? 0 : _step - 1);
      },
      child: Scaffold(
        appBar: TAppBar(
          title: titles[_step],
          subtitle: '${_s.name} · Step $visible of $_steps',
          center: true,
          onBack: () =>
              _step == 0 ? context.pop() : setState(() => _step = _step == 2 && !_hasQuestions ? 0 : _step - 1),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: StepProgress(step: visible, total: _steps),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0.06, 0), end: Offset.zero).animate(animation),
                    child: child,
                  ),
                ),
                child: ListView(
                  key: ValueKey(_step),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    ...switch (_step) {
                      0 => _membersStep(),
                      1 => _questionsStep(),
                      _ => _reviewStep(),
                    },
                    if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
                  ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          leading: PriceSummary(
            caption: 'Entry fee',
            value: formatPkr(_total, freeLabel: 'Free'),
          ),
          child: FilledButton(
            onPressed: _busy ? null : _next,
            child: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(
                    _step < 2
                        ? 'Continue'
                        : (_s.needsApproval ? 'Send application' : (_total > 0 ? 'Register and pay' : 'Register')),
                  ),
          ),
        ),
      ),
    );
  }

  List<Widget> _membersStep() => [
    if (widget.profileIncomplete) ...[
      TCard(
        color: context.tokens.surfaceLow,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your details (saved to your account)', style: context.text.titleSmall),
            const SizedBox(height: 10),
            const FieldLabel('Your full name'),
            TextField(
              controller: _profileName,
              decoration: InputDecoration(errorText: _errors['p-name']),
            ),
            const SizedBox(height: 10),
            const FieldLabel('Your mobile number'),
            TextField(
              controller: _profilePhone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(hintText: '0300 1234567', errorText: _errors['p-phone']),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
    ],
    if (!_solo) ...[
      const FieldLabel('Team name'),
      TextField(
        controller: _teamName,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(hintText: 'e.g. Neural Sparks', errorText: _errors['team']),
      ),
      const SizedBox(height: 14),
      Text(
        'Members (${_s.teamMin == _s.teamMax ? _s.teamMax : '${_s.teamMin}–${_s.teamMax}'})',
        style: context.text.headlineSmall,
      ),
      const SizedBox(height: 6),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: !_leadPlays,
        onChanged: (v) => setState(() {
          _leadPlays = v != true;
          _members = [_leadPlays ? _leaderAnswers : <String, Object>{}, ..._members.skip(1)];
        }),
        title: Text('I am registering the team but not taking part', style: context.text.titleSmall),
        subtitle: const Text('e.g. a faculty advisor or society rep. You still manage the team and pay.'),
      ),
      const SizedBox(height: 6),
    ],
    MembersEditor(
      form: _form,
      members: _members,
      errors: _errors,
      min: _s.teamMin,
      max: _s.teamMax,
      leadPlays: _leadPlays,
      onChanged: (m) => setState(() => _members = m),
    ),
  ];

  List<Widget> _questionsStep() => [
    if (_form.visibleTeam.isNotEmpty) ...[
      Text(_solo ? 'A few more details' : 'About your team', style: context.text.headlineSmall),
      const SizedBox(height: 12),
      for (final f in _form.visibleTeam) ...[
        FormFieldInput(
          key: ValueKey('t-${f.id}'),
          field: f,
          value: _team[f.id],
          error: _errors['t-${f.id}'],
          onChanged: (v) => setState(() {
            final a = <String, Object>{..._team};
            if (v == null) {
              a.remove(f.id);
            } else {
              a[f.id] = v;
            }
            _team = a;
          }),
        ),
        const SizedBox(height: 14),
      ],
    ],
    if ((_s.feePaisa ?? 0) > 0 && !_s.needsApproval) ...[
      const FieldLabel('Promo or ambassador code (optional)'),
      TextField(
        controller: _code,
        textCapitalization: TextCapitalization.characters,
        style: monoStyle(size: 15),
        decoration: const InputDecoration(hintText: 'e.g. FAST20'),
      ),
    ],
  ];

  List<Widget> _reviewStep() => [
    TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_s.name, style: context.text.titleMedium),
          Text(widget.eventName, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
          const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
          if (!_solo) Text('Team: ${_teamName.text.trim()}', style: context.text.titleSmall),
          for (final (i, m) in _members.indexed)
            Text('${i + 1}. ${(m['name'] as String?) ?? ''}', style: context.text.bodyMedium),
          const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Divider()),
          Row(
            children: [
              Expanded(
                child: Text(
                  _s.feeMode == 'per_member' && !_solo
                      ? 'Entry (${_members.length} × ${formatPkr(_s.feePaisa ?? 0)})'
                      : 'Entry fee',
                ),
              ),
              Text(formatPkr(_total, freeLabel: 'Free'), style: context.text.titleLarge),
            ],
          ),
          if (_code.text.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Pill(
                'Code ${_code.text.trim().toUpperCase()} is checked when you submit',
                tone: PillTone.success,
                dense: true,
              ),
            ),
        ],
      ),
    ),
    const SizedBox(height: 12),
    if (_s.needsApproval)
      const InfoBanner(
        icon: Icons.how_to_reg_outlined,
        title: 'Apply first, pay later',
        body: 'The society reviews your team. If you are accepted, pay within 48 hours from Tickets › Competitions.',
      )
    else if (_total > 0)
      const InfoBanner(
        icon: Icons.timer_outlined,
        title: 'Your place is held for 60 minutes while you pay',
        body: 'Next, transfer to the society and upload the screenshot. Every member gets a ticket in their own name.',
      )
    else
      const InfoBanner(
        tone: PillTone.success,
        icon: Icons.celebration_outlined,
        title: 'Free entry',
        body: 'Tickets are ready right away.',
      ),
  ];
}
