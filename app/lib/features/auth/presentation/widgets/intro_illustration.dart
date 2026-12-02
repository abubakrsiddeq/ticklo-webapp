import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:ticklo/core/theme/app_colors.dart';

/// Drawn illustrations for the three intro steps: a ticket on a mint panel
/// with campus, payment or offline symbols around it.
class IntroIllustration extends StatelessWidget {
  const IntroIllustration({super.key, required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    final icons = switch (step) {
      0 => (Icons.school_rounded, Icons.music_note_rounded, Icons.celebration_rounded),
      1 => (Icons.account_balance_rounded, Icons.receipt_long_rounded, Icons.verified_rounded),
      _ => (Icons.wifi_off_rounded, Icons.qr_code_2_rounded, Icons.door_front_door_rounded),
    };
    return AspectRatio(
      aspectRatio: 1.15,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFEAF6EE),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: TickloColors.outlineVariant.withValues(alpha: 0.6)),
        ),
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth;
            return Stack(
              children: [
                Positioned(
                  left: w * 0.06,
                  bottom: w * 0.08,
                  child: _Blob(size: w * 0.34, color: TickloColors.green.withValues(alpha: 0.14)),
                ),
                Positioned(
                  right: w * 0.04,
                  top: w * 0.06,
                  child: _Blob(size: w * 0.26, color: TickloColors.navy.withValues(alpha: 0.07)),
                ),
                Center(
                  child: Transform.rotate(
                    angle: -math.pi / 22,
                    child: _MiniTicket(width: w * 0.58, done: step == 1),
                  ),
                ),
                Positioned(
                  left: w * 0.08,
                  top: w * 0.10,
                  child: _Bubble(icon: icons.$1, size: w * 0.15),
                ),
                Positioned(
                  right: w * 0.08,
                  top: w * 0.30,
                  child: _Bubble(icon: icons.$2, size: w * 0.13, green: true),
                ),
                Positioned(
                  right: w * 0.16,
                  bottom: w * 0.08,
                  child: _Bubble(icon: icons.$3, size: w * 0.14),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Blob extends StatelessWidget {
  const _Blob({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.icon, required this.size, this.green = false});
  final IconData icon;
  final double size;
  final bool green;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: green ? TickloColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(size * 0.32),
      boxShadow: [
        BoxShadow(color: TickloColors.navy.withValues(alpha: 0.10), blurRadius: 16, offset: const Offset(0, 6)),
      ],
    ),
    child: Icon(icon, size: size * 0.52, color: green ? Colors.white : TickloColors.navy),
  );
}

class _MiniTicket extends StatelessWidget {
  const _MiniTicket({required this.width, required this.done});
  final double width;
  final bool done;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(color: TickloColors.navy.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 12)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: TickloColors.navy,
            padding: EdgeInsets.all(width * 0.07),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(height: width * 0.045, width: width * 0.42, color: Colors.white.withValues(alpha: 0.9)),
                      SizedBox(height: width * 0.03),
                      Container(height: width * 0.03, width: width * 0.28, color: Colors.white.withValues(alpha: 0.4)),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: width * 0.03, vertical: width * 0.012),
                  decoration: BoxDecoration(color: TickloColors.green, borderRadius: BorderRadius.circular(99)),
                  child: Icon(done ? Icons.check : Icons.confirmation_number, size: width * 0.07, color: Colors.white),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(width * 0.08),
            child: Row(
              children: [
                _QrGlyph(size: width * 0.34),
                SizedBox(width: width * 0.07),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final f in [0.9, 0.6, 0.75])
                        Padding(
                          padding: EdgeInsets.only(bottom: width * 0.035),
                          child: FractionallySizedBox(
                            widthFactor: f,
                            child: Container(
                              height: width * 0.035,
                              decoration: BoxDecoration(
                                color: TickloColors.surfaceHigh,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A QR-looking pattern (decoration only, not a real code).
class _QrGlyph extends StatelessWidget {
  const _QrGlyph({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _QrPainter());
}

class _QrPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const n = 9;
    final cell = size.width / n;
    final paint = Paint()..color = TickloColors.navy;
    bool finder(int x, int y) {
      for (final (fx, fy) in [(0, 0), (n - 3, 0), (0, n - 3)]) {
        if (x >= fx && x < fx + 3 && y >= fy && y < fy + 3) return true;
      }
      return false;
    }

    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final on = finder(x, y) || ((x * 7 + y * 13 + x * y) % 5 < 2 && !(x < 4 && y < 4));
        if (!on) continue;
        final rect = Rect.fromLTWH(x * cell, y * cell, cell * 0.9, cell * 0.9);
        canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.2)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
