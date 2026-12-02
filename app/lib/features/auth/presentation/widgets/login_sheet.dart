import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/router/app_routes.dart';
import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/features/auth/presentation/widgets/social_login_section.dart';

/// "Log in to book Winter Gala 2026": asked only when it is needed, and the
/// person comes back to [next] afterwards (AUTH-07).
Future<void> showLoginSheet(BuildContext context, {required String title, String? body, required String next}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Text(title, style: sheetContext.text.headlineSmall)),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            if (body != null) ...[
              Text(body, style: sheetContext.text.bodyMedium?.copyWith(color: sheetContext.colors.onSurfaceVariant)),
            ],
            const SizedBox(height: 18),
            SocialLoginSection(
              onDone: () {
                Navigator.pop(sheetContext);
                context.go(next);
              },
              extra: FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  context.push(AppRoutes.loginNext(next));
                },
                icon: const Icon(Icons.mail_outline),
                label: const Text('Continue with email'),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(onPressed: () => Navigator.pop(sheetContext), child: const Text('Just keep browsing')),
          ],
        ),
      ),
    ),
  );
}
