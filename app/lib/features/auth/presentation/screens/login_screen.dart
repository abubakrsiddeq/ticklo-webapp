import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/field_label.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/domain/auth_failure.dart';
import 'package:ticklo/features/auth/presentation/after_login.dart';
import 'package:ticklo/features/auth/presentation/widgets/auth_header.dart';
import 'package:ticklo/features/auth/presentation/widgets/or_divider.dart';
import 'package:ticklo/features/auth/presentation/widgets/social_login_section.dart';

/// AUTH-01 log in: Google, Apple or email and password. [next] is where to
/// return afterwards (AUTH-07).
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.next});
  final String? next;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  String? _errorCode;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _errorCode = null;
    });
    try {
      await ref.read(authRepositoryProvider).login(email: _email.text, password: _password.text);
      if (mounted) await goAfterLogin(context, ref, widget.next);
    } on AuthFailure catch (e) {
      setState(() {
        _error = e.message;
        _errorCode = e.code;
      });
    } on Object {
      setState(() => _error = 'No internet connection. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    await ref.read(authRepositoryProvider).resendConfirmation(_email.text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('If this email is waiting for confirmation, a new link is on its way.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      body: SafeArea(
        child: Column(
          children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: AuthHeader()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: Form(
                  key: _form,
                  child: AutofillGroup(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Welcome back', style: context.text.headlineMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Log in to view your tickets and book campus events.',
                          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 24),
                        SocialLoginSection(onDone: () => goAfterLogin(context, ref, widget.next)),
                        const SizedBox(height: 20),
                        const OrDivider(),
                        const SizedBox(height: 20),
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
                          textInputAction: TextInputAction.next,
                          validator: validateEmail,
                        ),
                        const SizedBox(height: 16),
                        FieldLabel(
                          'Password',
                          trailing: InkWell(
                            onTap: () => context.push(AppRoutes.forgotPassword),
                            child: Text(
                              'Forgot password?',
                              style: context.text.labelMedium?.copyWith(color: context.colors.primary),
                            ),
                          ),
                        ),
                        TextFormField(
                          controller: _password,
                          decoration: InputDecoration(
                            hintText: 'Your password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                            ),
                          ),
                          obscureText: !_showPassword,
                          autofillHints: const [AutofillHints.password],
                          onFieldSubmitted: (_) => _submit(),
                          validator: validateLoginPassword,
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          ErrorBox(message: _error!),
                          if (_errorCode == 'unconfirmed')
                            TextButton(onPressed: _resend, child: const Text('Send the confirmation link again')),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                              : const Text('Log in'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('New to TickLO?', style: context.text.bodyMedium),
                  TextButton(
                    onPressed: () => context.pushReplacement(AppRoutes.signupNext(widget.next)),
                    child: const Text('Sign up'),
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
