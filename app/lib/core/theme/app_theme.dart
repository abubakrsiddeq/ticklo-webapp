import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:ticklo/core/theme/app_colors.dart';

/// Extra colours the Material scheme has no slot for (status tones, cards).
/// Read with `context.tokens`.
@immutable
class TickloTokens extends ThemeExtension<TickloTokens> {
  const TickloTokens({
    required this.success,
    required this.successContainer,
    required this.warning,
    required this.warningContainer,
    required this.info,
    required this.infoContainer,
    required this.danger,
    required this.dangerContainer,
    required this.neutral,
    required this.neutralContainer,
    required this.card,
    required this.cardBorder,
    required this.surfaceLow,
    required this.night,
    required this.onNight,
    required this.nightAccent,
  });

  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color info;
  final Color infoContainer;
  final Color danger;
  final Color dangerContainer;
  final Color neutral;
  final Color neutralContainer;
  final Color card;
  final Color cardBorder;
  final Color surfaceLow;

  /// Deep navy surfaces (ticket header, gate banner) and their text.
  final Color night;
  final Color onNight;
  final Color nightAccent;

  static const light = TickloTokens(
    success: TickloColors.primary,
    successContainer: TickloColors.primaryContainer,
    warning: TickloColors.warning,
    warningContainer: TickloColors.warningContainer,
    info: TickloColors.info,
    infoContainer: TickloColors.infoContainer,
    danger: TickloColors.danger,
    dangerContainer: TickloColors.dangerContainer,
    neutral: TickloColors.onSurfaceVariant,
    neutralContainer: TickloColors.surfaceHigh,
    card: TickloColors.surface,
    cardBorder: TickloColors.outlineVariant,
    surfaceLow: TickloColors.surfaceLow,
    night: TickloColors.navy,
    onNight: Colors.white,
    nightAccent: TickloColors.greenLight,
  );

  static const dark = TickloTokens(
    success: Color(0xFF64DE8C),
    successContainer: Color(0xFF113B24),
    warning: Color(0xFFFFB86B),
    warningContainer: Color(0xFF3D2604),
    info: Color(0xFFB5C8E3),
    infoContainer: Color(0xFF1F3247),
    danger: Color(0xFFFFB4AB),
    dangerContainer: Color(0xFF5C0A0A),
    neutral: Color(0xFFB8C4CE),
    neutralContainer: Color(0xFF283645),
    card: Color(0xFF121B24),
    cardBorder: Color(0xFF2D3C4A),
    surfaceLow: Color(0xFF16212B),
    night: Color(0xFF16212B),
    onNight: Colors.white,
    nightAccent: Color(0xFF64DE8C),
  );

  @override
  TickloTokens copyWith() => this;

  @override
  TickloTokens lerp(ThemeExtension<TickloTokens>? other, double t) => t < 0.5 ? this : (other as TickloTokens? ?? this);
}

extension TickloThemeX on BuildContext {
  TickloTokens get tokens => Theme.of(this).extension<TickloTokens>() ?? TickloTokens.light;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
}

/// Ticket codes, reference codes and phone numbers (Source Code Pro).
TextStyle monoStyle({double size = 14, FontWeight weight = FontWeight.w500, Color? color}) =>
    GoogleFonts.sourceCodePro(fontSize: size, fontWeight: weight, letterSpacing: 0.4, color: color);

/// The app theme for light or dark mode (D-111).
ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final tokens = dark ? TickloTokens.dark : TickloTokens.light;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: dark ? const Color(0xFF64DE8C) : TickloColors.primary,
    onPrimary: dark ? const Color(0xFF00391A) : Colors.white,
    primaryContainer: dark ? const Color(0xFF113B24) : TickloColors.primaryContainer,
    onPrimaryContainer: dark ? const Color(0xFFD8F5E3) : TickloColors.onPrimaryContainer,
    secondary: dark ? const Color(0xFFB5C8E3) : TickloColors.navy,
    onSecondary: dark ? TickloColors.navy : Colors.white,
    secondaryContainer: dark ? const Color(0xFF1F3247) : TickloColors.infoContainer,
    onSecondaryContainer: dark ? const Color(0xFFD1E4FF) : TickloColors.navy,
    tertiary: dark ? const Color(0xFFFFB2BA) : const Color(0xFFA33448),
    onTertiary: Colors.white,
    error: dark ? const Color(0xFFFFB4AB) : TickloColors.danger,
    onError: dark ? const Color(0xFF690005) : Colors.white,
    errorContainer: dark ? const Color(0xFF93000A) : TickloColors.dangerContainer,
    onErrorContainer: dark ? const Color(0xFFFFDAD6) : const Color(0xFF93000A),
    surface: dark ? const Color(0xFF0B1218) : TickloColors.background,
    onSurface: dark ? const Color(0xFFE8EFF5) : TickloColors.navy,
    onSurfaceVariant: dark ? const Color(0xFFB8C4CE) : TickloColors.onSurfaceVariant,
    surfaceContainerLowest: dark ? const Color(0xFF070C10) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF121B24) : TickloColors.surfaceLow,
    surfaceContainer: dark ? const Color(0xFF16212B) : TickloColors.surfaceContainer,
    surfaceContainerHigh: dark ? const Color(0xFF1E2B38) : TickloColors.surfaceHigh,
    surfaceContainerHighest: dark ? const Color(0xFF283645) : const Color(0xFFDCE3DE),
    outline: dark ? const Color(0xFF7D8B96) : TickloColors.outline,
    outlineVariant: dark ? const Color(0xFF2D3C4A) : TickloColors.outlineVariant,
    inverseSurface: dark ? const Color(0xFFE8EFF5) : TickloColors.navy,
    onInverseSurface: dark ? TickloColors.navy : TickloColors.surfaceLow,
    inversePrimary: dark ? TickloColors.primary : const Color(0xFF64DE8C),
    shadow: dark ? Colors.black : TickloColors.navy,
    scrim: dark ? Colors.black : TickloColors.navy,
  );

  final base = ThemeData(brightness: brightness).textTheme;
  TextStyle display(double size, double height, double spacing) => GoogleFonts.wixMadeforDisplay(
    fontSize: size,
    height: height / size,
    fontWeight: FontWeight.w700,
    letterSpacing: spacing,
  );
  TextStyle body(double size, double height, FontWeight weight, [double spacing = 0]) =>
      GoogleFonts.instrumentSans(fontSize: size, height: height / size, fontWeight: weight, letterSpacing: spacing);

  final text = base
      .copyWith(
        displayLarge: display(40, 44, -0.5),
        displayMedium: display(30, 36, -0.4),
        displaySmall: display(28, 34, -0.4),
        headlineLarge: display(26, 32, -0.3),
        headlineMedium: display(24, 30, -0.3),
        headlineSmall: display(20, 26, -0.2),
        titleLarge: display(18, 24, -0.1),
        titleMedium: body(16, 22, FontWeight.w600),
        titleSmall: body(14, 20, FontWeight.w600),
        bodyLarge: body(16, 24, FontWeight.w400),
        bodyMedium: body(14, 20, FontWeight.w400),
        bodySmall: body(12, 16, FontWeight.w400),
        labelLarge: body(15, 20, FontWeight.w600),
        labelMedium: body(13, 18, FontWeight.w600, 0.1),
        labelSmall: body(11, 14, FontWeight.w600, 0.2),
      )
      .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

  final radius = BorderRadius.circular(14);
  final buttonText = text.labelLarge?.copyWith(fontWeight: FontWeight.w700);
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    textTheme: text,
    extensions: [tokens],
    scaffoldBackgroundColor: scheme.surface,
    splashFactory: InkSparkle.splashFactory,
    // Smooth screen changes: iOS swipe-back slide, Android fade-forward with predictive back.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.7), thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: tokens.card,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: tokens.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: radius),
        side: BorderSide(color: scheme.outlineVariant),
        backgroundColor: tokens.card,
        foregroundColor: scheme.onSurface,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: scheme.primary, textStyle: text.labelLarge),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.card,
      hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant.withValues(alpha: 0.7)),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: scheme.error),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      floatingLabelBehavior: FloatingLabelBehavior.never,
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      side: BorderSide(color: scheme.outlineVariant),
      labelStyle: text.labelMedium,
      backgroundColor: tokens.card,
      selectedColor: scheme.secondary,
      secondaryLabelStyle: text.labelMedium?.copyWith(color: scheme.onSecondary),
      checkmarkColor: scheme.onSecondary,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: tokens.card,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: scheme.inverseSurface,
      contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: tokens.card,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      height: 68,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => text.labelSmall?.copyWith(
          fontSize: 12,
          color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
          fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w600,
        ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? scheme.primary : scheme.onSurfaceVariant,
          size: 24,
        ),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: scheme.primary,
      linearTrackColor: scheme.surfaceContainerHigh,
    ),
    checkboxTheme: CheckboxThemeData(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5))),
  );
}
