import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

enum PillTone { success, warning, info, danger, neutral, brand, night, outline }

/// Small rounded label: status, tags, counts.
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.tone = PillTone.neutral, this.icon, this.dense = false});

  final String label;
  final PillTone tone;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final scheme = context.colors;
    final (bg, fg, border) = switch (tone) {
      PillTone.success => (t.successContainer, t.success, null),
      PillTone.warning => (t.warningContainer, t.warning, null),
      PillTone.info => (t.infoContainer, t.info, null),
      PillTone.danger => (t.dangerContainer, t.danger, null),
      PillTone.neutral => (t.neutralContainer, t.neutral, null),
      PillTone.brand => (scheme.primary, scheme.onPrimary, null),
      PillTone.night => (t.night, t.onNight, null),
      PillTone.outline => (t.card, scheme.onSurface, scheme.outlineVariant),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 8 : 10, vertical: dense ? 2 : 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(
                color: fg,
                fontSize: dense ? 11 : 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
