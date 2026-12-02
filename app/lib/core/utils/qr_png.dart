import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:ticklo/core/theme/app_colors.dart';

/// A QR as a PNG: navy on white with a quiet zone (for sharing or saving).
Future<Uint8List?> qrPng(String data, {double size = 900, int level = QrErrorCorrectLevel.M}) async {
  final painter = QrPainter(
    data: data,
    version: QrVersions.auto,
    errorCorrectionLevel: level,
    eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: TickloColors.navy),
    dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: TickloColors.navy),
  );
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawRect(Rect.fromLTWH(0, 0, size, size), Paint()..color = Colors.white);
  final margin = size / 15;
  canvas.translate(margin, margin);
  painter.paint(canvas, Size(size - 2 * margin, size - 2 * margin));
  final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return bytes?.buffer.asUint8List();
}
