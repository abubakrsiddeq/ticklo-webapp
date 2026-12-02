import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/config/env.dart';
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
import 'package:ticklo/features/auth/presentation/widgets/password_checklist.dart';
import 'package:ticklo/features/auth/presentation/widgets/social_login_section.dart';
import 'package:url_launcher/url_launcher.dart';

/// AUTH-01 sign up with email (confirmation link) or Google / Apple.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key, this.next});
  final String? next;

  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;
  String? _errorCode;

  @override
  void initState() {
    super.initState();
    _password.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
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
      final needsConfirmation = await ref
          .read(authRepositoryProvider)
          .signup(fullName: _name.text, email: _email.text, password: _password.text);
      if (!mounted) return;
      if (needsConfirmation) {
        await context.push(AppRoutes.checkEmail(_email.text.trim()));
      } else {
        await goAfterLogin(context, ref, widget.next);
      }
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

  TextSpan _link(String text, String path) => TextSpan(
    text: text,
    style: TextStyle(color: context.colors.primary, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
    recognizer: TapGestureRecognizer()..onTap = () => launchUrl(Env.site(path), mode: LaunchMode.externalApplication),
  );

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
                        Text('Create your account', style: context.text.headlineMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Get your campus tickets and offline QR passes in one place.',
                          style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 22),
                        SocialLoginSection(onDone: () => goAfterLogin(context, ref, widget.next)),
                        const SizedBox(height: 20),
                        const OrDivider(),
                        const SizedBox(height: 20),
                        const FieldLabel('Full name'),
                        TextFormField(
                          controller: _name,
                          decoration: const InputDecoration(
                            hintText: 'Your full name',
                            helperText: 'Letters only, as shown on your student card',
                          ),
                          textCapitalization: TextCapitalization.words,
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.next,
                          validator: validateFullName,
                        ),
                        const SizedBox(height: 14),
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
                        const SizedBox(height: 14),
                        const FieldLabel('Password'),
                        TextFormField(
                          controller: _password,
                          decoration: InputDecoration(
                            hintText: 'Create a password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: _showPassword ? 'Hide password' : 'Show password',
                              icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                              onPressed: () => setState(() => _showPassword = !_showPassword),
                            ),
                          ),
                          obscureText: !_showPassword,
                          autofillHints: const [AutofillHints.newPassword],
                          onFieldSubmitted: (_) => _submit(),
                          validator: (v) => validateNewPassword(v, email: _email.text),
                        ),
                        const SizedBox(height: 10),
                        PasswordChecklist(password: _password.text),
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(
                            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
                            children: [
                              const TextSpan(text: "By creating an account, you agree to TickLO's "),
                              _link('Terms of Service', '/terms'),
                              const TextSpan(text: ' and '),
                              _link('Privacy Policy', '/privacy'),
                              const TextSpan(text: '.'),
                            ],
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 14),
                          ErrorBox(message: _error!),
                          if (_errorCode == 'exists')
                            TextButton(
                              onPressed: () => context.pushReplacement(AppRoutes.loginNext(widget.next)),
                              child: const Text('Log in instead'),
                            ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: _busy ? null : _submit,
                          child: _busy
                              ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                              : const Text('Create account'),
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
                  Text('Already have an account?', style: context.text.bodyMedium),
                  TextButton(
                    onPressed: () => context.pushReplacement(AppRoutes.loginNext(widget.next)),
                    child: const Text('Log in'),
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
