import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/error_box.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/domain/auth_failure.dart';
import 'package:ticklo/features/auth/presentation/auth_providers.dart';
import 'package:ticklo/features/auth/presentation/widgets/social_login_buttons.dart';

/// Google and Apple login with its own busy, error and "finish in the browser"
/// states (D-107). [onDone] runs once the person is logged in.
class SocialLoginSection extends ConsumerStatefulWidget {
  const SocialLoginSection({super.key, required this.onDone, this.extra});

  final VoidCallback onDone;

  /// Shown under the two buttons (the login sheet adds "Continue with email").
  final Widget? extra;

  @override
  ConsumerState<SocialLoginSection> createState() => _SocialLoginSectionState();
}

class _SocialLoginSectionState extends ConsumerState<SocialLoginSection> {
  bool _busy = false;
  bool _waitingForBrowser = false;
  String? _error;

  void _fail(Object e) {
    if (e is AuthFailure && e.code == 'cancelled') return;
    setState(() => _error = e is AuthFailure ? e.message : 'No internet connection. Please try again.');
  }

  Future<void> _google() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await ref.read(authRepositoryProvider).startGoogleLogin();
      if (mounted) setState(() => _waitingForBrowser = true);
    } on Object catch (e) {
      _fail(e);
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
        widget.onDone();
      } else {
        setState(() => _waitingForBrowser = true);
      }
    } on Object catch (e) {
      _fail(e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _finishBrowserLogin(User user) async {
    setState(() => _waitingForBrowser = false);
    try {
      await ref.read(authRepositoryProvider).ensureNotSuspended(user);
      if (mounted) widget.onDone();
    } on Object catch (e) {
      _fail(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authStateProvider, (previous, next) {
      final user = next.value;
      if (_waitingForBrowser && user != null && previous?.value == null) _finishBrowserLogin(user);
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SocialLoginButtons(busy: _busy, onGoogle: _google, onApple: _apple),
        if (widget.extra != null) ...[const SizedBox(height: 10), widget.extra!],
        if (_waitingForBrowser) ...[
          const SizedBox(height: 10),
          Text(
            'Finish logging in in the browser. TickLO opens again by itself.',
            style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
        if (_error != null) ...[const SizedBox(height: 12), ErrorBox(message: _error!)],
      ],
    );
  }
}
