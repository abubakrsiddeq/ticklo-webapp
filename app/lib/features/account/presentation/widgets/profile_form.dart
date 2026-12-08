import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/pk_formats.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/avatar.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/permission_primer.dart';
import 'package:ticklo/core/widgets/pill.dart';
import 'package:ticklo/features/account/data/profile_repository.dart';
import 'package:ticklo/features/account/domain/profile.dart';
import 'package:ticklo/features/account/presentation/widgets/university_picker_sheet.dart';

/// Photo, name, mobile and university: used by "Complete your profile" and
/// "Edit profile" (AUTH-04). Calls [onSaved] after a successful save.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({
    super.key,
    required this.profile,
    required this.submitLabel,
    required this.onSaved,
    this.showEmail = false,
  });

  final Profile profile;
  final String submitLabel;
  final ValueChanged<String?> onSaved;
  final bool showEmail;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.fullName ?? '');
  late final _phone = TextEditingController(text: _localPhone(widget.profile.phone));
  late UniversityChoice? _uni = widget.profile.university == null ? null : KnownUniversity(widget.profile.university!);
  Uint8List? _photo;
  bool _busy = false;
  String? _error;

  /// +923214892014 -> "321 4892014" for the field next to the +92 box.
  static String _localPhone(String? phone) {
    final m = RegExp(r'^\+92(3\d{2})(\d{7})$').firstMatch(phone ?? '');
    return m == null ? '' : '${m.group(1)} ${m.group(2)}';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (!await askPrimer(context, PrimerKind.photos)) return;
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 600,
      maxHeight: 600,
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _photo = bytes);
  }

  String? _validatePhone(String? v) {
    final value = (v ?? '').trim();
    if (value.isEmpty) return 'Enter your mobile number';
    return normalizePhone('+92${value.replaceFirst(RegExp(r'^0'), '')}') == null ? pkPhoneHint : null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = ref.read(profileRepositoryProvider);
    try {
      String? universityId;
      String? message;
      switch (_uni) {
        case KnownUniversity(:final university):
          universityId = university.id;
        case OtherUniversity(:final name, :final city):
          universityId = await repo.requestUniversity(name: name, city: city);
          message = 'Profile saved. TickLO will check your university and add it soon.';
        case null:
          universityId = null;
      }
      final phone = '+92${_phone.text.trim().replaceFirst(RegExp(r'^0'), '')}';
      await repo.update(userId: widget.profile.id, fullName: _name.text, phone: phone, universityId: universityId);
      if (_photo != null) await repo.uploadAvatar(userId: widget.profile.id, jpeg: _photo!);
      ref.invalidate(profileProvider);
      widget.onSaved(message ?? 'Profile saved.');
    } on Object catch (e) {
      setState(
        () => _error = e.toString().contains('INVALID_UNIVERSITY')
            ? 'Check the university name and city.'
            : 'Could not save. Check your internet and try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Stack(
                children: [
                  _photo != null
                      ? ClipOval(child: Image.memory(_photo!, width: 96, height: 96, fit: BoxFit.cover))
                      : Avatar(name: widget.profile.displayName, url: widget.profile.avatarUrl, size: 96),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: context.colors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.tokens.card, width: 2),
                      ),
                      child: Icon(Icons.photo_camera_outlined, size: 16, color: context.colors.onPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(onPressed: _pickPhoto, child: const Text('Change photo')),
          ),
          Text(
            'Optional. It helps gate volunteers recognise you.',
            textAlign: TextAlign.center,
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          const FieldLabel('Full name'),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            validator: validateFullName,
          ),
          const SizedBox(height: 16),
          const FieldLabel('Mobile number'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: context.tokens.surfaceLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: context.colors.outlineVariant),
                ),
                child: Text(
                  '+92',
                  style: monoStyle(size: 15, weight: FontWeight.w600, color: context.colors.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumberNational],
                  style: monoStyle(size: 15, color: context.colors.onSurface),
                  decoration: const InputDecoration(hintText: '300 1234567'),
                  validator: _validatePhone,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Societies use it to reach you about your ticket.',
              style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 16),
          const FieldLabel('University'),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final picked = await showUniversityPicker(context);
              if (picked != null) setState(() => _uni = picked);
            },
            child: InputDecorator(
              decoration: const InputDecoration(suffixIcon: Icon(Icons.expand_more)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _uni?.label ?? 'Choose your university',
                      style: context.text.bodyLarge?.copyWith(
                        color: _uni == null ? context.colors.onSurfaceVariant : context.colors.onSurface,
                      ),
                    ),
                  ),
                  if (_uni is OtherUniversity) const Pill('Waiting for review', tone: PillTone.warning, dense: true),
                ],
              ),
            ),
          ),
          if (widget.showEmail && widget.profile.email != null) ...[
            const SizedBox(height: 16),
            FieldLabel(
              'Email',
              trailing: Text('Verified', style: context.text.labelSmall?.copyWith(color: context.colors.primary)),
            ),
            TextFormField(initialValue: widget.profile.email, enabled: false),
          ],
          if (_error != null) ...[const SizedBox(height: 14), ErrorBox(message: _error!)],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(widget.submitLabel),
          ),
        ],
      ),
    );
  }
}
