import 'dart:io';

import 'package:flutter/material.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// "Continue with Google" and "Continue with Apple" (AUTH-02, D-053, D-107).
/// On iPhone the Apple button is Apple's own (their design rules); elsewhere
/// it is drawn to match.
class SocialLoginButtons extends StatelessWidget {
  const SocialLoginButtons({super.key, required this.busy, required this.onGoogle, required this.onApple});

  /// A login is running: both buttons are disabled.
  final bool busy;
  final VoidCallback onGoogle;
  final VoidCallback onApple;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: busy ? null : onGoogle,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset('assets/brand/google-g.png', width: 20, height: 20, semanticLabel: ''),
              const SizedBox(width: 12),
              const Text('Continue with Google'),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (Platform.isIOS)
          IgnorePointer(
            ignoring: busy,
            child: Opacity(
              opacity: busy ? 0.5 : 1,
              child: SignInWithAppleButton(
                text: 'Continue with Apple',
                height: 52,
                style: dark ? SignInWithAppleButtonStyle.white : SignInWithAppleButtonStyle.black,
                borderRadius: const BorderRadius.all(Radius.circular(14)),
                onPressed: onApple,
              ),
            ),
          )
        else
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: dark ? Colors.white : const Color(0xFF0A1F33),
              foregroundColor: dark ? const Color(0xFF0A1F33) : Colors.white,
            ),
            onPressed: busy ? null : onApple,
            icon: const Icon(Icons.apple, size: 22),
            label: const Text('Continue with Apple'),
          ),
      ],
    );
  }
}
