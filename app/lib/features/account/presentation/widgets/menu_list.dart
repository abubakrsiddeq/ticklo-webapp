import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/t_card.dart';

/// One row of a grouped menu card.
class MenuItem {
  const MenuItem({required this.icon, required this.label, required this.onTap, this.trailing, this.danger = false});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Widget? trailing;
  final bool danger;
}

/// Rows with an icon and a chevron, in one card with hairlines between.
class MenuList extends StatelessWidget {
  const MenuList({super.key, required this.items});
  final List<MenuItem> items;

  @override
  Widget build(BuildContext context) {
    return TCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (final (i, item) in items.indexed) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            InkWell(
              onTap: item.onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                child: Row(
                  children: [
                    Icon(item.icon, size: 22, color: item.danger ? context.colors.error : context.colors.onSurface),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        item.label,
                        style: context.text.titleSmall?.copyWith(color: item.danger ? context.colors.error : null),
                      ),
                    ),
                    item.trailing ?? Icon(Icons.chevron_right, color: context.colors.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
