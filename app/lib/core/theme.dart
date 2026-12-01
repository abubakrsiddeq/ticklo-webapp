import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand colours from brand/README.md.
class TickloColors {
  static const navy = Color(0xFF0B1F3A);
  static const green = Color(0xFF0F9D58);

  /// Darker green for buttons and text so white text passes WCAG AA (D-016).
  static const greenDark = Color(0xFF0B7D47);

  /// Accents on dark backgrounds only.
  static const greenLight = Color(0xFF3DDC97);
  static const danger = Color(0xFFC62828);
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: TickloColors.green,
    brightness: brightness,
    primary: dark ? TickloColors.greenLight : TickloColors.greenDark,
    onPrimary: dark ? TickloColors.navy : Colors.white,
    secondary: TickloColors.navy,
    surface: dark ? const Color(0xFF0E1A2B) : Colors.white,
    onSurface: dark ? const Color(0xFFE8EDF3) : TickloColors.navy,
    error: TickloColors.danger,
  );

  final body = GoogleFonts.interTextTheme(ThemeData(brightness: brightness).textTheme);
  final headings = GoogleFonts.spaceGroteskTextTheme(body);
  final text = body.copyWith(
    displaySmall: headings.displaySmall?.copyWith(fontWeight: FontWeight.w700),
    headlineMedium: headings.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: headings.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: headings.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: body.titleMedium?.copyWith(fontWeight: FontWeight.w600),
  ).apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  final radius = BorderRadius.circular(14);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: text,
    scaffoldBackgroundColor: dark ? const Color(0xFF07111F) : const Color(0xFFF6F8FA),
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    cardTheme: CardThemeData(
      color: scheme.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.titleMedium,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: text.titleMedium,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF13233A) : const Color(0xFFF1F4F7),
      border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: scheme.primary, width: 2)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      indicatorColor: scheme.primary.withValues(alpha: 0.15),
      labelTextStyle: WidgetStatePropertyAll(text.labelMedium),
    ),
  );
}
