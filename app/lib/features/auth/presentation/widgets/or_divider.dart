import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// "or with email" between the social buttons and the form.
class OrDivider extends StatelessWidget {
  const OrDivider({super.key, this.label = 'or with email'});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Divider()),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(label, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        ),
        const Expanded(child: Divider()),
      ],
    );
  }
}
