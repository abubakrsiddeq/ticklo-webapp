import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:ticklo/core/settings/app_prefs.dart';
import 'package:ticklo/core/widgets/permission_primer.dart';

/// SCN-02: the camera with a green frame. Shows a clear message when the
/// camera permission is blocked or there is no camera. The first time, it
/// explains why TickLO needs the camera before the phone asks (D-142).
class ScannerCamera extends ConsumerStatefulWidget {
  const ScannerCamera({
    super.key,
    required this.controller,
    required this.onCode,
    required this.checking,
    this.frameColor = const Color(0xFF64DE8C),
  });

  final MobileScannerController controller;
  final ValueChanged<String> onCode;

  /// A scan is being checked on the server.
  final bool checking;

  /// Green at the gate, amber at the desk (D-086).
  final Color frameColor;

  @override
  ConsumerState<ScannerCamera> createState() => _ScannerCameraState();
}

class _ScannerCameraState extends ConsumerState<ScannerCamera> {
  late bool _primed = ref.read(appPrefsProvider).primerSeen(PrimerKind.camera.name);

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final onCode = widget.onCode;
    final checking = widget.checking;
    final frameColor = widget.frameColor;
    if (!_primed) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: AspectRatio(
          aspectRatio: 1,
          child: ColoredBox(
            color: Colors.black,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: PrimerCard(
                  kind: PrimerKind.camera,
                  dark: true,
                  onContinue: () async {
                    await ref.read(appPrefsProvider).markPrimerSeen(PrimerKind.camera.name);
                    if (mounted) setState(() => _primed = true);
                  },
                  onNotNow: () => Navigator.maybePop(context),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: controller,
              onDetect: (capture) {
                for (final b in capture.barcodes) {
                  final value = b.rawValue;
                  if (value != null && value.isNotEmpty) {
                    onCode(value);
                    return;
                  }
                }
              },
              errorBuilder: (context, error) => _CameraError(error: error, onRetry: controller.start),
            ),
            IgnorePointer(
              child: Center(
                child: FractionallySizedBox(
                  widthFactor: 0.68,
                  heightFactor: 0.68,
                  child: CustomPaint(painter: _CornersPainter(frameColor)),
                ),
              ),
            ),
            if (checking)
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ColoredBox(
                  color: Colors.black54,
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        ),
                        SizedBox(width: 8),
                        Text('Checking…', style: TextStyle(color: Colors.white)),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.error, required this.onRetry});
  final MobileScannerException error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (error.errorCode) {
      MobileScannerErrorCode.permissionDenied => (
        'Camera permission was blocked',
        'Open your phone Settings, find TickLO and allow the Camera. Then come back and tap Try again.',
      ),
      MobileScannerErrorCode.unsupported => ('No camera found', 'This device cannot scan QR codes. Use Find by name.'),
      _ => ('Could not start the camera', 'Close other apps that use the camera and try again.'),
    };
    return ColoredBox(
      color: Colors.black,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.no_photography_outlined, size: 56, color: Color(0xFFFCA5A5)),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(140, 44)),
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Four corner brackets of the scanning frame.
class _CornersPainter extends CustomPainter {
  _CornersPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final l = size.shortestSide * 0.18;
    const r = 14.0;
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, l)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(l, 0)
      ..moveTo(w - l, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, l)
      ..moveTo(w, h - l)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(w - l, h)
      ..moveTo(l, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, h - l);
    canvas.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant _CornersPainter old) => old.color != color;
}
