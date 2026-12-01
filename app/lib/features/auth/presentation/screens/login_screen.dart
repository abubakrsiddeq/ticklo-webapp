import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:ticklo/core/config/env.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/utils/validators.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/core/widgets/ticklo_logo.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/domain/auth_failure.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/auth/presentation/widgets/social_login_buttons.dart';
import 'package:url_launcher/url_launcher.dart';

/// AUTH-01 login and signup in one screen, switched with a segmented button.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key, this.startWithSignup = false});
  final bool startWithSignup;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _signup = widget.startWithSignup;
  bool _busy = false;

  /// Google / Apple login is open in the browser; it finishes when the app is opened again.
  bool _waitingForBrowser = false;
  bool _showPassword = false;
  String? _error;
  String? _errorCode;
  String? _sentTo; // signup done, waiting for the email confirmation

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
    final auth = ref.read(authRepositoryProvider);
    try {
      if (_signup) {
        final needsConfirmation = await auth.signup(fullName: _name.text, email: _email.text, password: _password.text);
        if (needsConfirmation) {
          setState(() => _sentTo = _email.text.trim());
          return;
        }
      } else {
        await auth.login(email: _email.text, password: _password.text);
      }
      if (mounted) context.go(AppRoutes.events);
    } on AuthFailure catch (e) {
      setState(() {
        _error = e.message;
        _errorCode = e.code;
      });
    } catch (_) {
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

  void _showError(AuthFailure e) {
    if (e.code == 'cancelled') return; // closed the Apple sheet: nothing to say
    setState(() {
      _error = e.message;
      _errorCode = e.code;
    });
  }

  Future<void> _google() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(authRepositoryProvider).startGoogleLogin();
      if (mounted) setState(() => _waitingForBrowser = true);
    } on AuthFailure catch (e) {
      _showError(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _apple() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final done = await ref.read(authRepositoryProvider).loginWithApple();
      if (!mounted) return;
      if (done) {
        context.go(AppRoutes.events);
      } else {
        setState(() => _waitingForBrowser = true);
      }
    } on AuthFailure catch (e) {
      _showError(e);
    } on Object {
      setState(() => _error = 'No internet connection. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The browser login came back (the app was opened by the login link).
  Future<void> _finishBrowserLogin(User user) async {
    setState(() => _waitingForBrowser = false);
    try {
      await ref.read(authRepositoryProvider).ensureNotSuspended(user);
      if (mounted) context.go(AppRoutes.events);
    } on AuthFailure catch (e) {
      _showError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    ref.listen(authStateProvider, (previous, next) {
      final user = next.value;
      if (_waitingForBrowser && user != null && previous?.value == null) _finishBrowserLogin(user);
    });
    return Scaffold(
      appBar: AppBar(leading: context.canPop() ? const BackButton() : null),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: _sentTo != null ? _checkEmail(theme) : _formView(theme),
            ),
          ),
        ),
      ),
    );
  }

  Widget _checkEmail(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(Icons.mark_email_read_outlined, size: 64, color: theme.colorScheme.primary),
        const SizedBox(height: 16),
        Text('Check your email', style: theme.textTheme.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(
          'We sent a link to $_sentTo. Open it to confirm your account, then come back and log in.',
          style: theme.textTheme.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => setState(() {
            _sentTo = null;
            _signup = false;
            _password.clear();
          }),
          child: const Text('I confirmed, log in'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _resend, child: const Text('Send the link again')),
      ],
    );
  }

  Widget _formView(ThemeData theme) {
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: TickloLogo(height: 44)),
          const SizedBox(height: 28),
          Text(
            _signup ? 'Create your account' : 'Welcome back',
            style: theme.textTheme.headlineSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            _signup ? 'Book tickets and keep them on your phone.' : 'Log in to see your tickets.',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          SocialLoginButtons(busy: _busy, onGoogle: _google, onApple: _apple),
          if (_waitingForBrowser) ...[
            const SizedBox(height: 10),
            Text(
              'Finish logging in in the browser. TickLO opens again by itself.',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(child: Divider()),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text('or with email', style: theme.textTheme.bodySmall),
              ),
              const Expanded(child: Divider()),
            ],
          ),
          const SizedBox(height: 20),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Log in')),
              ButtonSegment(value: true, label: Text('Sign up')),
            ],
            selected: {_signup},
            showSelectedIcon: false,
            onSelectionChanged: _busy
                ? null
                : (s) => setState(() {
                    _signup = s.first;
                    _error = null;
                  }),
          ),
          const SizedBox(height: 20),
          if (_signup) ...[
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full name'),
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.name],
              textInputAction: TextInputAction.next,
              validator: validateFullName,
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email'),
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.next,
            validator: validateEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            decoration: InputDecoration(
              labelText: 'Password',
              helperText: _signup ? 'At least 8 characters with a letter and a number' : null,
              suffixIcon: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: () => setState(() => _showPassword = !_showPassword),
              ),
            ),
            obscureText: !_showPassword,
            autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            validator: (v) => _signup ? validateNewPassword(v, email: _email.text) : validateLoginPassword(v),
          ),
          if (!_signup)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => launchUrl(Env.site('/reset-password'), mode: LaunchMode.externalApplication),
                child: const Text('Forgot password?'),
              ),
            ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            ErrorBox(message: _error!),
            if (_errorCode == 'unconfirmed')
              TextButton(onPressed: _resend, child: const Text('Send the confirmation link again')),
            if (_errorCode == 'exists')
              TextButton(onPressed: () => setState(() => _signup = false), child: const Text('Log in instead')),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                : Text(_signup ? 'Create account' : 'Log in'),
          ),
        ],
      ),
    );
  }
}
