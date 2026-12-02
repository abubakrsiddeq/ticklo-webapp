import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Full screen message with an optional action (empty lists, errors): a mint
/// circle with the icon, a title, a line of text and one button.
class MessageView extends StatelessWidget {
  const MessageView({super.key, required this.icon, required this.title, this.body, this.action, this.danger = false});
  final IconData icon;
  final String title;
  final String? body;
  final Widget? action;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: danger ? t.dangerContainer : t.successContainer, shape: BoxShape.circle),
              child: Icon(icon, size: 32, color: danger ? t.danger : context.colors.onSurface),
            ),
            const SizedBox(height: 18),
            Text(title, style: context.text.headlineSmall, textAlign: TextAlign.center),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(
                body!,
                style: context.text.bodyMedium?.copyWith(color: context.colors.onSurfaceVariant),
                textAlign: TextAlign.center,
              ),
            ],
            if (action != null) ...[const SizedBox(height: 22), action!],
          ],
        ),
      ),
    );
  }
}
