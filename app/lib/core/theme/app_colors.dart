import 'package:flutter/material.dart';

/// Colours of the app design (D-111): the Stitch "TickLO Design System" in
/// design/phase-a-b/.../ticklo_design_system.md, light mode first.
class TickloColors {
  // Brand marks (logo, decorative accents)
  static const green = Color(0xFF089B52);
  static const navy = Color(0xFF0A1F33);

  /// Primary actions, active states, verified ticks. White text passes AA.
  static const primary = Color(0xFF006A36);
  static const primaryContainer = Color(0xFFD8F5E3);
  static const onPrimaryContainer = Color(0xFF00210D);

  /// Kept for older call sites: the darker green for buttons and text.
  static const greenDark = primary;

  /// Accents on navy surfaces only.
  static const greenLight = Color(0xFF64DE8C);

  static const danger = Color(0xFFBA1A1A);
  static const dangerContainer = Color(0xFFFFDAD6);
  static const warning = Color(0xFF9A5000);
  static const warningContainer = Color(0xFFFFF0DB);
  static const info = Color(0xFF0A1F33);
  static const infoContainer = Color(0xFFE6EEF8);

  // Light surfaces
  static const background = Color(0xFFF7FAF8);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceLow = Color(0xFFF1F5F2);
  static const surfaceContainer = Color(0xFFEBF0EC);
  static const surfaceHigh = Color(0xFFE3EAE5);
  static const onSurfaceVariant = Color(0xFF42504A);
  static const outline = Color(0xFF6E7B74);
  static const outlineVariant = Color(0xFFC9D4CD);

  /// Gate and desk screens (camera chrome).
  static const scannerBackground = Color(0xFF0A1F33);
  static const scannerPanel = Color(0xFF13293F);
}
