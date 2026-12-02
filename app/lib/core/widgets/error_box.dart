import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// A red message box for form and loading errors.
class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.dangerContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.danger.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, color: t.danger, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(message, style: context.text.bodyMedium?.copyWith(color: t.danger)),
          ),
        ],
      ),
    );
  }
}
