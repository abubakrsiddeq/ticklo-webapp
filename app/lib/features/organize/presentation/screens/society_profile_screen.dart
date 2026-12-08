import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pick_image.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/copy_chip.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/message_view.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/skeleton.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/core/widgets/t_card.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/university_picker_sheet.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/data/society_repository.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// Society profile (design 112, the website's /org/<s>/settings): logo,
/// public link, the AMB-14 ambassador code, the society details and the
/// society head (owner only). Saved through the website's updateOrganization,
/// updateOrgHead and setOrgReferral.
class SocietyProfileScreen extends ConsumerWidget {
  const SocietyProfileScreen({super.key, required this.society});
  final String society;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(societyProfileProvider(society));
    final p = async.value;
    if (p == null) {
      return Scaffold(
        appBar: const TAppBar(title: 'Society profile', center: true),
        body: async.hasError
            ? MessageView(
                icon: async.error is OrgNotAllowed ? Icons.lock_outline : Icons.error_outline,
                title: async.error is OrgNotAllowed ? 'Not allowed' : 'Could not load the profile',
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
    return _ProfileForm(key: ValueKey(p.org.id), profile: p);
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({super.key, required this.profile});
  final SocietyProfile profile;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _org = widget.profile.org;
  late final _name = TextEditingController(text: _org.name);
  late final _about = TextEditingController(text: _org.about ?? '');
  late final _linkedin = TextEditingController(text: _org.socialLinks['linkedin'] ?? '');
  late final _instagram = TextEditingController(text: _org.socialLinks['instagram'] ?? '');
  late final _website = TextEditingController(text: _org.socialLinks['website'] ?? '');
  late String _type = widget.profile.type;
  final _scroll = ScrollController();

  /// A new university picked here; null keeps the saved one.
  UniversityChoice? _university;
  XFile? _logo;
  XFile? _proof;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _about, _linkedin, _instagram, _website]) {
      c.dispose();
    }
    _scroll.dispose();
    super.dispose();
  }

  void _toTop() {
    if (_scroll.hasClients) {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  /// The quick checks of the website form; the server checks everything again.
  Map<String, String> _check() {
    final e = <String, String>{};
    if (_name.text.trim().length < 2) e['name'] = 'Enter the society name';
    if (_university == null && _org.universityId == null) e['university_id'] = 'Choose your university';
    if (_logo == null && _org.logoUrl == null) e['logo'] = 'Logo is required';
    final li = _linkedin.text.trim().toLowerCase();
    if (li.isEmpty) {
      e['linkedin'] = 'LinkedIn page is required';
    } else if (!li.contains('linkedin.com')) {
      e['linkedin'] = 'Use a linkedin.com link';
    }
    final ig = _instagram.text.trim().toLowerCase();
    if (ig.isNotEmpty && !ig.contains('instagram.com')) e['instagram'] = 'Use an instagram.com link';
    return e;
  }

  Future<void> _save() async {
    final e = _check();
    setState(() {
      _errors = e;
      _error = e.isEmpty ? null : 'Please fix the highlighted fields.';
    });
    if (e.isNotEmpty) {
      _toTop();
      return;
    }
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final files = [
        if (_logo != null) await imagePart('logo', _logo!),
        if (_proof != null) await imagePart('proof', _proof!),
      ];
      for (final f in files) {
        if (f.length > maxUploadBytes) throw const ActionFailure('Each picture must be 5 MB or smaller.');
      }
      final uni = _university;
      final res = await ref
          .read(orgActionsProvider)
          .runForm(
            'org.update',
            [_org.slug, OrgActions.form],
            fields: {
              'name': _name.text.trim(),
              'type': _type,
              'about': _about.text.trim(),
              'linkedin': _linkedin.text.trim(),
              'instagram': _instagram.text.trim(),
              'website': _website.text.trim(),
              'university_id': switch (uni) {
                null => _org.universityId ?? '',
                KnownUniversity(:final university) => university.id,
                OtherUniversity() => 'other',
              },
              if (uni is OtherUniversity) 'new_university_name': uni.name,
              if (uni is OtherUniversity) 'new_university_city': uni.city,
            },
            files: files,
          );
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Society details saved.')));
      setState(() {
        _logo = null;
        _proof = null;
      });
      ref.invalidate(myOrgsProvider);
      ref.invalidate(societyProfileProvider(_org.slug));
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
      _toTop();
    } on Object catch (x) {
      setState(() => _error = actionError(x));
      _toTop();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final org = p.org;
    final locked = org.isSuspended;
    final link = Env.site('/s/${org.slug}').toString();
    final daysLeft = p.referralDaysLeft(DateTime.now());
    final muted = context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant);

    return Scaffold(
      appBar: TAppBar(title: 'Society profile', subtitle: org.name, center: true),
      body: ListView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          if (locked) ...[
            const InfoBanner(
              tone: PillTone.danger,
              icon: Icons.lock_outline,
              title: 'Locked while suspended',
              body: 'Society details cannot be changed until TickLO restores the society.',
            ),
            const SizedBox(height: 14),
          ],
          if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 14)],
          TCard(
            child: Column(
              children: [
                Row(
                  children: [
                    _logo != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: FutureBuilder(
                              future: _logo!.readAsBytes(),
                              builder: (_, s) => s.hasData
                                  ? Image.memory(s.data!, width: 64, height: 64, fit: BoxFit.cover)
                                  : const SizedBox(width: 64, height: 64),
                            ),
                          )
                        : Avatar(name: org.name, url: org.logoUrl, size: 64, square: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(org.name, style: context.text.titleMedium),
                          const SizedBox(height: 2),
                          Text(
                            link.replaceFirst(RegExp('^https?://'), ''),
                            style: monoStyle(size: 12, color: context.colors.onSurfaceVariant),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_errors['logo'] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_errors['logo']!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                        onPressed: locked
                            ? null
                            : () async {
                                final f = await pickImage(context, maxWidth: 1200, camera: false);
                                if (f != null) setState(() => _logo = f);
                              },
                        icon: const Icon(Icons.image_outlined, size: 18),
                        label: const Text('Change logo'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    CopyChip(value: link, label: 'Copy link'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (daysLeft != null && !locked) ...[
            _ReferralCard(slug: org.slug, daysLeft: daysLeft),
            const SizedBox(height: 14),
          ],
          LabeledField(
            label: 'Society name *',
            controller: _name,
            error: _errors['name'],
            enabled: !locked,
            capitalization: TextCapitalization.words,
          ),
          const FieldLabel('University *'),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: locked
                ? null
                : () async {
                    final c = await showUniversityPicker(context);
                    if (c != null) setState(() => _university = c);
                  },
            child: InputDecorator(
              decoration: InputDecoration(
                errorText: _errors['university_id'] ?? _errors['new_university_name'],
                suffixIcon: const Icon(Icons.keyboard_arrow_down),
                enabled: !locked,
              ),
              child: Text(_university?.label ?? org.universityName ?? 'Choose your university'),
            ),
          ),
          const SizedBox(height: 14),
          const FieldLabel('Type'),
          IgnorePointer(
            ignoring: locked,
            child: OptionCards<String>(
              options: const [
                ('society', 'Society', 'A student society or club'),
                ('department', 'Department', 'A university department or office'),
              ],
              value: _type,
              onChanged: (v) => setState(() => _type = v),
            ),
          ),
          const SizedBox(height: 14),
          LabeledField(
            label: 'About',
            controller: _about,
            hint: 'What you do and the events you run (shown on your public page)',
            maxLines: 4,
            error: _errors['about'],
            enabled: !locked,
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Links', style: context.text.titleMedium),
          ),
          LabeledField(
            label: 'LinkedIn page *',
            controller: _linkedin,
            hint: 'https://www.linkedin.com/company/yoursociety',
            keyboard: TextInputType.url,
            error: _errors['linkedin'],
            enabled: !locked,
          ),
          LabeledField(
            label: 'Instagram (optional)',
            controller: _instagram,
            hint: 'https://instagram.com/yoursociety',
            keyboard: TextInputType.url,
            error: _errors['instagram'],
            enabled: !locked,
          ),
          LabeledField(
            label: 'Website (optional)',
            controller: _website,
            hint: 'https://yoursociety.pk',
            keyboard: TextInputType.url,
            error: _errors['website'],
            enabled: !locked,
          ),
          if (!org.isApproved && !locked) ...[
            const FieldLabel('New proof document (optional)'),
            Text('Only if TickLO asked for a clearer proof that you run this society.', style: muted),
            const SizedBox(height: 8),
            ImagePickTile(
              file: _proof,
              emptyText: 'Add a photo',
              hint: 'JPG or PNG, up to 5 MB. A PDF can be sent from the website.',
              error: _errors['proof'],
              square: false,
              onPick: () async {
                final f = await pickImage(context);
                if (f != null) setState(() => _proof = f);
              },
            ),
          ],
          if (org.isOwner) ...[const SizedBox(height: 6), _HeadCard(profile: p, locked: locked)],
        ],
      ),
      bottomNavigationBar: locked
          ? null
          : BottomActionBar(
              child: FilledButton(onPressed: _busy ? null : _save, child: Text(_busy ? 'Saving…' : 'Save profile')),
            ),
    );
  }
}

/// AMB-14: the owner enters the code of the TickLO campus ambassador who
/// helped them sign up (once, in the first 30 days).
class _ReferralCard extends ConsumerStatefulWidget {
  const _ReferralCard({required this.slug, required this.daysLeft});
  final String slug;
  final int daysLeft;

  @override
  ConsumerState<_ReferralCard> createState() => _ReferralCardState();
}

class _ReferralCardState extends ConsumerState<_ReferralCard> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final code = _code.text.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
    if (code.isEmpty || code.length > 16) {
      setState(() => _error = 'Enter the code');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref.read(orgActionsProvider).run('org.setReferral', [widget.slug, code]);
      messenger.showSnackBar(
        SnackBar(content: Text(res.message ?? 'Thanks! The ambassador gets credit for bringing you.')),
      );
      ref.invalidate(societyProfileProvider(widget.slug));
    } on ActionFailure catch (x) {
      setState(() => _error = x.fieldErrors['code'] == null ? x.message : '${x.fieldErrors['code']}: ${x.message}');
    } on Object catch (x) {
      setState(() => _error = actionError(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return TCard(
      color: t.successContainer.withValues(alpha: 0.5),
      borderColor: t.success.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.campaign_outlined, color: t.success),
              const SizedBox(width: 8),
              Expanded(child: Text('Campus ambassador code', style: context.text.titleSmall)),
              Pill(
                widget.daysLeft == 1 ? '1 day left' : '${widget.daysLeft} days left',
                tone: PillTone.success,
                dense: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Did a TickLO campus ambassador help you sign up? Enter their code so they get credit. You can do this once.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  textCapitalization: TextCapitalization.characters,
                  autocorrect: false,
                  style: monoStyle(size: 15),
                  decoration: InputDecoration(hintText: 'e.g. SAAD', errorText: _error, errorMaxLines: 3),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                onPressed: _busy ? null : _send,
                child: const Text('Add code'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// D-061: who leads the society (owner only).
class _HeadCard extends ConsumerWidget {
  const _HeadCard({required this.profile, required this.locked});
  final SocietyProfile profile;
  final bool locked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final head = profile.head;
    final me = ref.watch(profileProvider).value;
    final isMe = head != null && head.isSubmitter && head.email.toLowerCase() == (me?.email ?? '').toLowerCase();
    return TCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Society head', style: context.text.titleMedium),
          const SizedBox(height: 10),
          if (head == null)
            Text(
              'Your society has no head details yet. Add them so TickLO can verify your society.',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            )
          else
            Row(
              children: [
                Avatar(name: head.name, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${head.name}${isMe ? ' (You)' : ''}', style: context.text.titleSmall),
                      Text(
                        [formatPhone(head.phone), head.email].where((s) => s.isNotEmpty).join(' · '),
                        style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          if (!locked) ...[
            const SizedBox(height: 12),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => _HeadSheet(slug: profile.org.slug, head: head, isMe: isMe),
              ),
              child: Text(head == null ? 'Add the society head' : 'Change'),
            ),
          ],
        ],
      ),
    );
  }
}

class _HeadSheet extends ConsumerStatefulWidget {
  const _HeadSheet({required this.slug, required this.head, required this.isMe});
  final String slug;
  final OrgHead? head;
  final bool isMe;

  @override
  ConsumerState<_HeadSheet> createState() => _HeadSheetState();
}

class _HeadSheetState extends ConsumerState<_HeadSheet> {
  late String? _role = widget.head == null ? null : (widget.isMe ? 'self' : 'other');
  late final _name = TextEditingController(text: widget.head?.name ?? '');
  late final _phone = TextEditingController(text: formatPhone(widget.head?.phone));
  late final _email = TextEditingController(text: widget.isMe ? '' : (widget.head?.email ?? ''));
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(String? myEmail) async {
    final e = <String, String>{};
    if (_role == null) e['head_role'] = 'Tell us who leads the society';
    if (_name.text.trim().length < 2) e['head_name'] = "Enter the head's full name";
    if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
      e['head_phone'] = 'Enter a mobile number like 0300 1234567';
    }
    if (_role == 'other' && !_email.text.contains('@')) e['head_email'] = 'Enter a valid email address';
    setState(() {
      _errors = e;
      _error = null;
    });
    if (e.isNotEmpty) return;
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final res = await ref
          .read(orgActionsProvider)
          .runForm(
            'org.updateHead',
            [widget.slug, OrgActions.form],
            fields: {
              'head_role': _role!,
              'head_name': _name.text.trim(),
              'head_phone': _phone.text.trim(),
              'head_email': _role == 'self' ? (myEmail ?? '') : _email.text.trim(),
            },
          );
      messenger.showSnackBar(SnackBar(content: Text(res.message ?? 'Society head saved.')));
      ref.invalidate(societyProfileProvider(widget.slug));
      navigator.pop();
    } on ActionFailure catch (x) {
      setState(() {
        _error = x.message;
        _errors = x.fieldErrors;
      });
    } on Object catch (x) {
      setState(() => _error = actionError(x));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(profileProvider).value;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Who leads the society?', style: context.text.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Change this when the president, chairperson or lead changes. TickLO may contact them to verify.',
                style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 10)],
              OptionCards<String>(
                options: const [
                  ('self', 'I am the head', 'Use my account'),
                  ('other', 'Someone else', 'Add their details'),
                ],
                value: _role,
                onChanged: (v) => setState(() {
                  _role = v;
                  if (v == 'self') {
                    _name.text = me?.fullName ?? _name.text;
                    if (_phone.text.isEmpty) _phone.text = formatPhone(me?.phone);
                  }
                }),
              ),
              if (_errors['head_role'] != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _errors['head_role']!,
                    style: context.text.bodySmall?.copyWith(color: context.colors.error),
                  ),
                ),
              const SizedBox(height: 14),
              if (_role != null) ...[
                LabeledField(
                  label: 'Full name *',
                  controller: _name,
                  error: _errors['head_name'],
                  capitalization: TextCapitalization.words,
                ),
                if (_role == 'other')
                  LabeledField(
                    label: 'Email *',
                    controller: _email,
                    keyboard: TextInputType.emailAddress,
                    error: _errors['head_email'],
                  )
                else ...[
                  InfoBanner(
                    icon: Icons.mail_outline,
                    title: 'Email: ${me?.email ?? 'your account email'}',
                    body: 'Taken from your account.',
                  ),
                  const SizedBox(height: 14),
                ],
                LabeledField(
                  label: 'Mobile *',
                  controller: _phone,
                  hint: '0300 1234567',
                  keyboard: TextInputType.phone,
                  error: _errors['head_phone'],
                ),
              ],
              FilledButton(
                onPressed: _busy ? null : () => _save(me?.email),
                child: Text(_busy ? 'Saving…' : 'Save society head'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
