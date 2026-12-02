import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Sticky bar at the bottom of a screen: optional summary on the left, one
/// main action on the right (or full width).
class BottomActionBar extends StatelessWidget {
  const BottomActionBar({super.key, required this.child, this.leading, this.below});

  final Widget child;
  final Widget? leading;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.surfaceContainerLowest,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: context.colors.outlineVariant.withValues(alpha: 0.6)))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (leading != null) ...[leading!, const SizedBox(width: 16)],
                    Expanded(child: child),
                  ],
                ),
                if (below != null) ...[const SizedBox(height: 8), below!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "From / Rs 1,200" style summary for [BottomActionBar.leading].
class PriceSummary extends StatelessWidget {
  const PriceSummary({super.key, required this.caption, required this.value, this.struck});

  final String caption;
  final String value;
  final String? struck;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (struck != null)
          Text(
            struck!,
            style: context.text.bodySmall?.copyWith(
              color: context.colors.onSurfaceVariant,
              decoration: TextDecoration.lineThrough,
            ),
          )
        else
          Text(caption, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
        Text(
          value,
          style: context.text.titleLarge?.copyWith(color: struck != null ? context.colors.primary : null),
        ),
      ],
    );
  }
}
