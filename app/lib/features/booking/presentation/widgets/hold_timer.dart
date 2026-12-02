import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_theme.dart';

/// Seconds left until [until] as "58:42".
String mmss(Duration left) {
  final secs = left.isNegative ? 0 : left.inSeconds;
  return '${(secs ~/ 60).toString().padLeft(2, '0')}:${(secs % 60).toString().padLeft(2, '0')}';
}

/// Rebuilds every second until [until]; runs [onExpired] once at zero.
class Ticking extends StatefulWidget {
  const Ticking({super.key, required this.until, required this.builder, this.onExpired});
  final DateTime until;
  final Widget Function(BuildContext context, Duration left) builder;
  final VoidCallback? onExpired;

  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  Timer? _timer;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_fired && !widget.until.isAfter(DateTime.now())) {
        _fired = true;
        widget.onExpired?.call();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.until.difference(DateTime.now()));
}

/// PAY-02 hold timer as a draining ring: green, amber under 10 minutes, red under 2.
class HoldRing extends StatelessWidget {
  const HoldRing({super.key, required this.until, required this.onExpired, this.size = 96, this.total = 60});
  final DateTime until;
  final VoidCallback onExpired;
  final double size;

  /// Minutes in a full hold.
  final int total;

  @override
  Widget build(BuildContext context) {
    return Ticking(
      until: until,
      onExpired: onExpired,
      builder: (context, left) {
        final t = context.tokens;
        final color = left.inMinutes < 2 ? t.danger : (left.inMinutes < 10 ? t.warning : context.colors.primary);
        final fraction = (left.inSeconds / (total * 60)).clamp(0.0, 1.0);
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _RingPainter(fraction: fraction, color: color, track: context.colors.surfaceContainerHigh),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    mmss(left),
                    style: monoStyle(size: size * 0.18, weight: FontWeight.w700, color: context.colors.onSurface),
                  ),
                  Text('left', style: context.text.bodySmall?.copyWith(color: context.colors.onSurfaceVariant)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.fraction, required this.color, required this.track});
  final double fraction;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.09;
    final rect = Offset(stroke / 2, stroke / 2) & Size(size.width - stroke, size.height - stroke);
    final base = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = stroke;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * fraction, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) => old.fraction != fraction || old.color != color;
}
