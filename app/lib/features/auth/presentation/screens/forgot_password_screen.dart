import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/domain/auth_failure.dart';
import 'package:ticklo/features/auth/presentation/widgets/auth_header.dart';

/// AUTH-03 in three steps: email, check your email, new password (the link
/// opens TickLO's reset page, where the new password is set).
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authRepositoryProvider).sendPasswordReset(_email.text);
      if (mounted) setState(() => _sent = true);
    } on AuthFailure catch (e) {
      setState(() => _error = e.message);
    } on Object {
      setState(() => _error = 'No internet connection. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _steps() {
    final step = _sent ? 1 : 0;
    const labels = ['1. Email', '2. Check', '3. Password'];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.tokens.surfaceLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: i == step ? context.tokens.card : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: context.text.labelMedium?.copyWith(
                    color: i <= step ? context.colors.onSurface : context.colors.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthHeader(),
                const SizedBox(height: 12),
                _steps(),
                const SizedBox(height: 24),
                Text(_sent ? 'Check your email' : 'Reset your password', style: context.text.headlineMedium),
                const SizedBox(height: 6),
                Text(
                  _sent
                      ? 'If an account exists for ${_email.text.trim()}, a reset link is on its way.'
                      : 'Enter the email linked to your TickLO account and we will send you a reset link.',
                  style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                ),
                const SizedBox(height: 22),
                if (!_sent) ...[
                  const FieldLabel('Email'),
                  TextFormField(
                    controller: _email,
                    decoration: const InputDecoration(
                      hintText: 'you@university.edu.pk',
                      prefixIcon: Icon(Icons.mail_outline),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.email],
                    onFieldSubmitted: (_) => _send(),
                    validator: validateEmail,
                  ),
                ] else
                  const InfoBanner(
                    icon: Icons.password_rounded,
                    title: 'Step 3 happens on the TickLO page',
                    body: 'Open the link in the email, choose your new password there, then come back and log in.',
                  ),
                if (_error != null) ...[const SizedBox(height: 14), ErrorBox(message: _error!)],
                const Spacer(),
                if (!_sent)
                  FilledButton(
                    onPressed: _busy ? null : _send,
                    child: _busy
                        ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                        : const Text('Send reset link'),
                  )
                else ...[
                  FilledButton(onPressed: () => context.go(AppRoutes.login), child: const Text('Back to Log in')),
                  TextButton(onPressed: () => setState(() => _sent = false), child: const Text('Use another email')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
