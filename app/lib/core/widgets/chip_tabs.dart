import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// One chip of [ChipTabs]: a label and an optional red count badge.
class ChipTab {
  const ChipTab(this.label, {this.badge = 0});
  final String label;
  final int badge;
}

/// Horizontally scrolling filter chips; the selected one is navy.
class ChipTabs extends StatelessWidget {
  const ChipTabs({
    super.key,
    required this.tabs,
    required this.selected,
    required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 20),
  });

  final List<ChipTab> tabs;
  final int selected;
  final ValueChanged<int> onChanged;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            _Chip(tab: tabs[i], selected: i == selected, onTap: () => onChanged(i)),
          ],
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.tab, required this.selected, required this.onTap});
  final ChipTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colors;
    return Material(
      color: selected ? scheme.secondary : context.tokens.surfaceLow,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? scheme.secondary : scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tab.label,
                style: context.text.labelMedium?.copyWith(
                  color: selected ? scheme.onSecondary : scheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (tab.badge > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: scheme.error, borderRadius: BorderRadius.circular(999)),
                  child: Text(
                    '${tab.badge}',
                    style: context.text.labelSmall?.copyWith(color: scheme.onError, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
