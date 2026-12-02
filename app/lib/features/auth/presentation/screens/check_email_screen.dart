import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/info_banner.dart';
import 'package:ticklo/features/auth/data/auth_repository.dart';
import 'package:ticklo/features/auth/presentation/widgets/auth_header.dart';
import 'package:url_launcher/url_launcher.dart';

/// After sign up: the confirmation link went out (D-052: it opens on any device).
class CheckEmailScreen extends ConsumerStatefulWidget {
  const CheckEmailScreen({super.key, required this.email});
  final String email;

  @override
  ConsumerState<CheckEmailScreen> createState() => _CheckEmailScreenState();
}

class _CheckEmailScreenState extends ConsumerState<CheckEmailScreen> {
  static const _cooldown = 60;
  int _wait = _cooldown;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _wait = _cooldown);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_wait <= 1) t.cancel();
      if (mounted) setState(() => _wait--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    await ref.read(authRepositoryProvider).resendConfirmation(widget.email);
    _startTimer();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('A new link is on its way.')));
  }

  Future<void> _openMail() async {
    // iOS opens the Mail app; Android asks which email app to use.
    final uri = Platform.isIOS ? Uri.parse('message://') : Uri.parse('mailto:');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Open your email app to find the link.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.surfaceContainerLowest,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthHeader(),
              const Spacer(),
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: context.tokens.successContainer,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Icon(Icons.mark_email_unread_rounded, size: 36, color: context.colors.onSurface),
                ),
              ),
              const SizedBox(height: 22),
              Text('Check your email', style: context.text.headlineMedium, textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(
                'We sent a verification link to',
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: context.tokens.surfaceLow,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: context.colors.outlineVariant),
                  ),
                  child: Text(widget.email, style: context.text.titleSmall),
                ),
              ),
              const SizedBox(height: 22),
              const InfoBanner(
                icon: Icons.devices_outlined,
                title: 'Open it on any device',
                body: 'You can open the link on your laptop or another phone, then come back here and log in.',
              ),
              const Spacer(flex: 2),
              FilledButton.icon(
                onPressed: _openMail,
                icon: const Icon(Icons.mail_outline),
                label: const Text('Open mail app'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: _wait > 0 ? null : _resend,
                child: Text(_wait > 0 ? 'Resend email in ${_wait}s' : 'Resend email'),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(onPressed: () => context.pop(), child: const Text('Change email')),
                  TextButton(onPressed: () => context.go(AppRoutes.login), child: const Text('Back to Log in')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
