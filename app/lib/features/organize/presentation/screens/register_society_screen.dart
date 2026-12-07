import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pick_image.dart';
import 'package:ticklo/core/widgets/bottom_action_bar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/core/widgets/step_progress.dart';
import 'package:ticklo/core/widgets/t_app_bar.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/presentation/widgets/university_picker_sheet.dart';
import 'package:ticklo/features/organize/data/org_actions.dart';
import 'package:ticklo/features/organize/data/organize_repository.dart';
import 'package:ticklo/features/organize/presentation/widgets/org_form.dart';

/// ORG-01 Register a society (D-133), in 3 steps: identity and links, the
/// society head, proof and review. Sent to the website's createOrganization,
/// so the checks, the upload rules and the email to TickLO are the website's.
class RegisterSocietyScreen extends ConsumerStatefulWidget {
  const RegisterSocietyScreen({super.key});

  @override
  ConsumerState<RegisterSocietyScreen> createState() => _RegisterSocietyScreenState();
}

class _RegisterSocietyScreenState extends ConsumerState<RegisterSocietyScreen> {
  int _step = 0;
  final _name = TextEditingController();
  final _about = TextEditingController();
  final _linkedin = TextEditingController();
  final _instagram = TextEditingController();
  final _website = TextEditingController();
  final _headName = TextEditingController();
  final _headEmail = TextEditingController();
  final _headPhone = TextEditingController();
  final _referral = TextEditingController();
  UniversityChoice? _university;
  String _type = 'society';
  String? _headRole;
  XFile? _logo;
  XFile? _proof;
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _about, _linkedin, _instagram, _website, _headName, _headEmail, _headPhone, _referral]) {
      c.dispose();
    }
    super.dispose();
  }

  static const _stepTitles = ['Identity & links', 'Society head', 'Proof & review'];

  /// Same quick checks as the website form; the server checks everything again.
  Map<String, String> _check(int step) {
    final e = <String, String>{};
    if (step == 0) {
      if (_name.text.trim().length < 2) e['name'] = 'Enter the society name';
      if (_university == null) e['university_id'] = 'Choose your university';
      if (_logo == null) e['logo'] = 'Logo is required';
      final li = _linkedin.text.trim().toLowerCase();
      if (li.isEmpty) {
        e['linkedin'] = 'LinkedIn page is required';
      } else if (!li.contains('linkedin.com')) {
        e['linkedin'] = 'Use a linkedin.com link';
      }
      final ig = _instagram.text.trim().toLowerCase();
      if (ig.isNotEmpty && !ig.contains('instagram.com')) e['instagram'] = 'Use an instagram.com link';
    } else if (step == 1) {
      if (_headRole == null) e['head_role'] = 'Tell us who leads the society';
      if (_headName.text.trim().length < 2) e['head_name'] = 'Enter the head\'s full name';
      if (_headPhone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
        e['head_phone'] = 'Enter a mobile number like 0300 1234567';
      }
      if (_headRole == 'other' && !_headEmail.text.contains('@')) e['head_email'] = 'Enter a valid email address';
    } else {
      if (_proof == null) e['proof'] = 'Add a photo of your proof';
    }
    return e;
  }

  int _stepOf(Map<String, String> errors) {
    const first = {
      'name',
      'university_id',
      'new_university_name',
      'new_university_city',
      'logo',
      'linkedin',
      'instagram',
      'website',
      'about',
      'type',
    };
    const second = {'head_role', 'head_name', 'head_phone', 'head_email'};
    if (errors.keys.any(first.contains)) return 0;
    if (errors.keys.any(second.contains)) return 1;
    return 2;
  }

  void _next() {
    final e = _check(_step);
    setState(() => _errors = e);
    if (e.isNotEmpty) return;
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _send();
    }
  }

  Future<void> _send() async {
    final profile = ref.read(profileProvider).value;
    final uni = _university!;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final files = [await imagePart('logo', _logo!), await imagePart('proof', _proof!)];
      for (final f in files) {
        if (f.length > maxUploadBytes) throw const ActionFailure('Each picture must be 5 MB or smaller.');
      }
      final res = await ref
          .read(orgActionsProvider)
          .runForm(
            'org.create',
            [OrgActions.form],
            fields: {
              'name': _name.text.trim(),
              'type': _type,
              'about': _about.text.trim(),
              'linkedin': _linkedin.text.trim(),
              'instagram': _instagram.text.trim(),
              'website': _website.text.trim(),
              'university_id': switch (uni) {
                KnownUniversity(:final university) => university.id,
                OtherUniversity() => 'other',
              },
              if (uni is OtherUniversity) 'new_university_name': uni.name,
              if (uni is OtherUniversity) 'new_university_city': uni.city,
              'head_role': _headRole!,
              'head_name': _headName.text.trim(),
              'head_phone': _headPhone.text.trim(),
              'head_email': _headRole == 'self' ? (profile?.email ?? '') : _headEmail.text.trim(),
              'referral_code': _referral.text.trim(),
            },
            files: files,
          );
      ref.invalidate(myOrgsProvider);
      final slug = Uri.tryParse(res.redirect ?? '')?.pathSegments.elementAtOrNull(1);
      if (!mounted) return;
      if (slug != null) await ref.read(appPrefsProvider).setLastOrg(slug);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Society registered. TickLO will review it, usually within 24 hours.')),
      );
      context.go(AppRoutes.organize);
    } on ActionFailure catch (e) {
      setState(() {
        _error = e.message;
        _errors = e.fieldErrors;
        if (e.fieldErrors.isNotEmpty) _step = _stepOf(e.fieldErrors);
      });
    } on Object catch (e) {
      setState(() => _error = actionError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _step--);
      },
      child: Scaffold(
        appBar: TAppBar(
          title: 'Register a society',
          subtitle: 'Step ${_step + 1} of 3 · ${_stepTitles[_step]}',
          onBack: _step == 0 ? null : () => setState(() => _step--),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            StepProgress(step: _step + 1, total: 3),
            const SizedBox(height: 18),
            if (_error != null) ...[ErrorBox(message: _error!), const SizedBox(height: 14)],
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_step),
                child: switch (_step) {
                  0 => _identity(context),
                  1 => _head(context, profile?.fullName, profile?.phone, profile?.email),
                  _ => _review(context),
                },
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomActionBar(
          child: FilledButton(
            onPressed: _busy ? null : _next,
            child: Text(_busy ? 'Sending…' : (_step < 2 ? 'Continue' : 'Send to TickLO')),
          ),
        ),
      ),
    );
  }

  Widget _identity(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledField(
          label: 'Society name *',
          controller: _name,
          hint: 'e.g. LUMS Music Society',
          error: _errors['name'],
          capitalization: TextCapitalization.words,
        ),
        const FieldLabel('University *'),
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () async {
            final c = await showUniversityPicker(context);
            if (c != null) setState(() => _university = c);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              errorText: _errors['university_id'] ?? _errors['new_university_name'],
              suffixIcon: const Icon(Icons.keyboard_arrow_down),
            ),
            child: Text(_university?.label ?? 'Choose your university'),
          ),
        ),
        const SizedBox(height: 14),
        const FieldLabel('Type'),
        OptionCards<String>(
          options: const [
            ('society', 'Society', 'A student society or club'),
            ('department', 'Department', 'A university department or office'),
          ],
          value: _type,
          onChanged: (v) => setState(() => _type = v),
        ),
        const SizedBox(height: 14),
        const FieldLabel('Society logo *'),
        ImagePickTile(
          file: _logo,
          emptyText: 'Add your logo',
          hint: 'Square PNG or JPG, up to 5 MB',
          error: _errors['logo'],
          onPick: () async {
            final f = await pickImage(context, maxWidth: 1200, camera: false);
            if (f != null) setState(() => _logo = f);
          },
        ),
        LabeledField(
          label: 'LinkedIn page *',
          controller: _linkedin,
          hint: 'https://www.linkedin.com/company/yoursociety',
          keyboard: TextInputType.url,
          error: _errors['linkedin'],
          helper: 'TickLO checks this page to verify your society.',
        ),
        LabeledField(
          label: 'Instagram (optional)',
          controller: _instagram,
          hint: 'https://instagram.com/yoursociety',
          keyboard: TextInputType.url,
          error: _errors['instagram'],
        ),
        LabeledField(
          label: 'Website (optional)',
          controller: _website,
          hint: 'https://yoursociety.pk',
          keyboard: TextInputType.url,
          error: _errors['website'],
        ),
        LabeledField(
          label: 'About your society',
          controller: _about,
          hint: 'What you do and the events you run',
          maxLines: 4,
          error: _errors['about'],
        ),
      ],
    );
  }

  Widget _head(BuildContext context, String? myName, String? myPhone, String? myEmail) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Who leads the society?', style: context.text.titleLarge),
        const SizedBox(height: 4),
        Text(
          'The president, chairperson or lead. TickLO may contact them to verify.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
        const SizedBox(height: 14),
        OptionCards<String>(
          options: const [('self', 'I am the head', 'Use my account'), ('other', 'Someone else', 'Add their details')],
          value: _headRole,
          onChanged: (v) => setState(() {
            _headRole = v;
            if (v == 'self') {
              if (_headName.text.isEmpty) _headName.text = myName ?? '';
              if (_headPhone.text.isEmpty) _headPhone.text = myPhone ?? '';
            }
          }),
        ),
        if (_errors['head_role'] != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(_errors['head_role']!, style: context.text.bodySmall?.copyWith(color: context.colors.error)),
          ),
        const SizedBox(height: 16),
        if (_headRole != null) ...[
          LabeledField(
            label: 'Full name *',
            controller: _headName,
            error: _errors['head_name'],
            capitalization: TextCapitalization.words,
          ),
          if (_headRole == 'other')
            LabeledField(
              label: 'Email *',
              controller: _headEmail,
              keyboard: TextInputType.emailAddress,
              error: _errors['head_email'],
            )
          else
            InfoBanner(
              icon: Icons.mail_outline,
              title: 'Email: ${myEmail ?? 'your account email'}',
              body: 'Taken from your account.',
            ),
          if (_headRole == 'self') const SizedBox(height: 14),
          LabeledField(
            label: 'Mobile *',
            controller: _headPhone,
            hint: '0300 1234567',
            keyboard: TextInputType.phone,
            error: _errors['head_phone'],
          ),
        ],
      ],
    );
  }

  Widget _review(BuildContext context) {
    final rows = [
      ('Society', _name.text.trim()),
      ('University', _university?.label ?? ''),
      ('Type', _type == 'society' ? 'Society' : 'Department'),
      ('LinkedIn', _linkedin.text.trim()),
      ('Head', '${_headName.text.trim()}${_headRole == 'self' ? ' (you)' : ''}'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FieldLabel('Proof that you run this society *'),
        Text(
          'A photo of a letter from the university, a society card or a page that lists you on the team.',
          style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
        ),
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
        LabeledField(
          label: 'TickLO campus ambassador code (optional)',
          controller: _referral,
          hint: 'e.g. CAMPUS-LMS26',
          mono: true,
          capitalization: TextCapitalization.characters,
          error: _errors['referral_code'],
        ),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.tokens.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.tokens.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text('Review', style: context.text.titleMedium)),
                  const Pill('Free on TickLO', tone: PillTone.success, dense: true),
                ],
              ),
              const SizedBox(height: 10),
              for (final (k, v) in rows)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 90,
                        child: Text(k, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                      ),
                      Expanded(child: Text(v, style: context.text.bodyMedium)),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const InfoBanner(
          icon: Icons.schedule,
          title: 'TickLO checks every society by hand',
          body: 'Usually within 24 hours. You can prepare events while you wait.',
        ),
      ],
    );
  }
}
