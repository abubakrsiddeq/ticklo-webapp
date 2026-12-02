import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Live password rules under the sign up field (same rules as validateNewPassword).
class PasswordChecklist extends StatelessWidget {
  const PasswordChecklist({super.key, required this.password});
  final String password;

  @override
  Widget build(BuildContext context) {
    final rules = [
      ('At least 8 characters', password.length >= 8),
      ('Includes a letter (A-Z)', RegExp(r'\p{L}', unicode: true).hasMatch(password)),
      ('Includes a number (0-9)', RegExp(r'\d').hasMatch(password)),
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.tokens.surfaceLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.colors.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Column(
        children: [
          for (final (label, ok) in rules)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      ok ? Icons.check_circle : Icons.radio_button_unchecked,
                      key: ValueKey(ok),
                      size: 18,
                      color: ok ? context.colors.primary : context.colors.outline,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(label, style: context.text.bodySmall?.copyWith(fontSize: 13)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
