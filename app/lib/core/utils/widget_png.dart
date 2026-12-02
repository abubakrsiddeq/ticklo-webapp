import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Draws [child] off screen (in the app's overlay, far to the left, so the
/// person never sees it) and returns it as a PNG. The child keeps the app's
/// theme and fonts. Images inside it must be loaded first (precacheImage).
Future<Uint8List?> widgetPng(BuildContext context, Widget child, {double pixelRatio = 3}) async {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return null;
  final key = GlobalKey();
  final entry = OverlayEntry(
    builder: (_) => Positioned(
      left: -10000,
      top: 0,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: RepaintBoundary(
            key: key,
            child: MediaQuery(
              // Fixed text size so the image looks the same on every phone.
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
              child: Material(type: MaterialType.transparency, child: child),
            ),
          ),
        ),
      ),
    ),
  );
  overlay.insert(entry);
  try {
    // One frame builds, lays out and paints it.
    await WidgetsBinding.instance.endOfFrame;
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null || !boundary.hasSize) return null;
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes?.buffer.asUint8List();
  } finally {
    entry.remove();
  }
}
