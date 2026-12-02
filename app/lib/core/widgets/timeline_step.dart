import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

enum TimelineState { done, current, next }

/// One step of a vertical status timeline (order status, history).
class TimelineStep extends StatelessWidget {
  const TimelineStep({
    super.key,
    required this.title,
    required this.state,
    this.body,
    this.trailing,
    this.last = false,
    this.icon,
  });

  final String title;
  final String? body;
  final String? trailing;
  final TimelineState state;
  final bool last;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (bg, fg, ic) = switch (state) {
      TimelineState.done => (context.colors.primary, context.colors.onPrimary, icon ?? Icons.check),
      TimelineState.current => (t.warningContainer, t.warning, icon ?? Icons.schedule),
      TimelineState.next => (t.surfaceLow, context.colors.outline, icon ?? Icons.circle_outlined),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: bg,
                  shape: BoxShape.circle,
                  border: state == TimelineState.current ? Border.all(color: t.warning, width: 1.5) : null,
                ),
                child: Icon(ic, size: 16, color: fg),
              ),
              if (!last)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: state == TimelineState.done ? context.colors.primary : context.colors.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : 16, top: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: context.text.titleSmall?.copyWith(
                            color: state == TimelineState.next ? context.colors.onSurfaceVariant : null,
                          ),
                        ),
                      ),
                      if (trailing != null)
                        Text(
                          trailing!,
                          style: context.text.labelSmall?.copyWith(
                            color: state == TimelineState.current ? t.warning : context.colors.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  if (body != null)
                    Text(body!, style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
