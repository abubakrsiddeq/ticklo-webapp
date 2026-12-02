import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// "Book with confidence": why a first-time buyer can trust a society.
class ConfidenceBox extends StatelessWidget {
  const ConfidenceBox({super.key});

  @override
  Widget build(BuildContext context) {
    const lines = [
      (Icons.verified_user_rounded, 'Society and event approved by TickLO'),
      (Icons.account_balance_rounded, 'Your payment goes straight to the society account'),
      (Icons.offline_pin_rounded, 'Your QR ticket stays saved and works offline at the gate'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.tokens.surfaceLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.colors.outlineVariant.withValues(alpha: 0.8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Book with confidence', style: context.text.titleSmall),
          const SizedBox(height: 10),
          for (final (icon, text) in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, size: 18, color: context.colors.primary),
                  const SizedBox(width: 10),
                  Expanded(child: Text(text, style: context.text.bodySmall?.copyWith(fontSize: 13))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
