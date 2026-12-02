import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:ticklo/core/theme/app_theme.dart';
import 'package:ticklo/core/widgets/circle_icon_button.dart';

/// Top bar of full screens: round back button, title (+ subtitle), actions.
class TAppBar extends StatelessWidget implements PreferredSizeWidget {
  const TAppBar({
    super.key,
    this.title,
    this.subtitle,
    this.actions = const [],
    this.center = false,
    this.showBack = true,
    this.closeIcon = false,
    this.onBack,
    this.border = true,
    this.subtitleColor,
  });

  final String? title;
  final String? subtitle;
  final List<Widget> actions;
  final bool center;
  final bool showBack;
  final bool closeIcon;
  final VoidCallback? onBack;
  final bool border;
  final Color? subtitleColor;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    final titleBlock = title == null
        ? const SizedBox.shrink()
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              Text(title!, style: context.text.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (subtitle != null)
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.bodySmall?.copyWith(
                    color: subtitleColor ?? context.colors.onSurfaceVariant,
                    fontWeight: subtitleColor == null ? null : FontWeight.w600,
                  ),
                ),
            ],
          );
    final back = showBack
        ? CircleIconButton(
            icon: closeIcon ? Icons.close : Icons.arrow_back,
            tooltip: closeIcon ? 'Close' : 'Back',
            onPressed: onBack ?? () => context.canPop() ? context.pop() : context.go('/'),
          )
        : null;
    return Material(
      color: context.colors.surfaceContainerLowest,
      child: SafeArea(
        bottom: false,
        child: Container(
          height: 64,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: border
                ? Border(bottom: BorderSide(color: context.colors.outlineVariant.withValues(alpha: 0.6)))
                : null,
          ),
          child: center
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 56), child: titleBlock),
                    if (back != null) Align(alignment: Alignment.centerLeft, child: back),
                    if (actions.isNotEmpty)
                      Align(
                        alignment: Alignment.centerRight,
                        child: Row(mainAxisSize: MainAxisSize.min, children: actions),
                      ),
                  ],
                )
              : Row(
                  children: [
                    if (back != null) ...[back, const SizedBox(width: 14)],
                    Expanded(child: titleBlock),
                    ...actions,
                  ],
                ),
        ),
      ),
    );
  }
}
