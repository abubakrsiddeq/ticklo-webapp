import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/pill.dart';

/// Tinted box with an icon, a bold line and an optional body.
class InfoBanner extends StatelessWidget {
  const InfoBanner({
    super.key,
    required this.title,
    this.body,
    this.icon,
    this.tone = PillTone.info,
    this.trailing,
    this.onTap,
  });

  final String title;
  final String? body;
  final IconData? icon;
  final PillTone tone;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg) = switch (tone) {
      PillTone.success || PillTone.brand => (t.successContainer, t.success),
      PillTone.warning => (t.warningContainer, t.warning),
      PillTone.danger => (t.dangerContainer, t.danger),
      PillTone.neutral || PillTone.outline => (t.surfaceLow, context.colors.onSurfaceVariant),
      PillTone.night => (t.night, t.onNight),
      PillTone.info => (t.infoContainer, t.info),
    };
    final textColor = tone == PillTone.night ? t.onNight : context.colors.onSurface;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: fg.withValues(alpha: tone == PillTone.night ? 0 : 0.18)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 10)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.text.titleSmall?.copyWith(color: tone == PillTone.night ? textColor : fg),
                    ),
                    if (body != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        body!,
                        style: context.text.bodySmall?.copyWith(color: textColor.withValues(alpha: 0.85), fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}
