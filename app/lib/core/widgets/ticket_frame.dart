import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// The ticket shape: navy header, a dashed tear line with a notch on each
/// side, then the white stub. The design's signature component.
class TicketFrame extends StatelessWidget {
  const TicketFrame({super.key, required this.header, required this.body, this.headerColor, this.notchColor});

  final Widget header;
  final Widget body;
  final Color? headerColor;

  /// Colour behind the ticket, so the notches look cut out.
  final Color? notchColor;

  static const _radius = 28.0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final behind = notchColor ?? Theme.of(context).scaffoldBackgroundColor;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_radius),
        boxShadow: [
          BoxShadow(color: context.colors.shadow.withValues(alpha: 0.08), blurRadius: 28, offset: const Offset(0, 10)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_radius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: t.card,
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(color: t.cardBorder),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: headerColor ?? t.night,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: t.onNight),
                  child: header,
                ),
              ),
              SizedBox(
                height: 34,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: CustomPaint(
                        painter: _DashPainter(context.colors.outlineVariant),
                        size: const Size(double.infinity, 2),
                      ),
                    ),
                    Positioned(
                      left: -13,
                      child: _Notch(color: behind, border: t.cardBorder),
                    ),
                    Positioned(
                      right: -13,
                      child: _Notch(color: behind, border: t.cardBorder),
                    ),
                  ],
                ),
              ),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

class _Notch extends StatelessWidget {
  const _Notch({required this.color, required this.border});
  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      border: Border.all(color: border),
    ),
  );
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, size.height / 2), Offset((x + 7).clamp(0, size.width), size.height / 2), paint);
      x += 13;
    }
  }

  @override
  bool shouldRepaint(covariant _DashPainter oldDelegate) => oldDelegate.color != color;
}
