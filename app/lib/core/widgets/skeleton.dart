import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// A soft pulsing placeholder block while content loads.
class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 16, this.width, this.radius = 12});
  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = context.colors.surfaceContainerHigh;
    final b = context.tokens.surfaceLow;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        height: widget.height,
        width: widget.width,
        decoration: BoxDecoration(
          color: Color.lerp(a, b, _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Card-shaped placeholders for lists (events, tickets, societies).
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 4, this.tall = false});
  final int count;
  final bool tall;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.tokens.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.tokens.cardBorder),
            ),
            child: tall
                ? const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(height: 160, radius: 14),
                      SizedBox(height: 12),
                      SkeletonBox(height: 12, width: 140),
                      SizedBox(height: 8),
                      SkeletonBox(height: 18, width: 220),
                      SizedBox(height: 8),
                      SkeletonBox(height: 12, width: 180),
                    ],
                  )
                : const Row(
                    children: [
                      SkeletonBox(height: 72, width: 72, radius: 14),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SkeletonBox(height: 12, width: 120),
                            SizedBox(height: 8),
                            SkeletonBox(height: 16),
                            SizedBox(height: 8),
                            SkeletonBox(height: 12, width: 160),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
      ],
    );
  }
}
