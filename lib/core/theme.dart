import 'package:flutter/material.dart';

/// Plain-white design tokens (confirmed v2, warm cream superseded).
abstract final class DirectoColors {
  static const Color bg = Color(0xFFFFFFFF);
  static const Color panel = Color(0xFFF5F5F6);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE8E8EA);
  static const Color ink = Color(0xFF1C1C1E);
  static const Color secondary = Color(0xFF6E6E73);
  static const Color faint = Color(0xFFA1A1A6);

  static const Color terracotta = Color(0xFFFF5027);
  static const Color terracottaSoftBorder = Color(0xFFFFC4B2);
  static const Color green = Color(0xFF1B6B4A);
  static const Color red = Color(0xFFB42318);

  static const Color warnBg = Color(0xFFFFF3D6);
  static const Color warnBorder = Color(0xFFF2C94C);
  static const Color warnText = Color(0xFF7A5200);

  static const Color uberBg = Color(0xFF000000);
  static const Color uberText = Color(0xFFFFFFFF);
  static const Color deliverooBg = Color(0xFF00CCBC);
  static const Color deliverooText = Color(0xFF00332E);

  static const Color statusNouvelleBg = Color(0xFFFDEEE8);
  static const Color statusNouvelleText = Color(0xFFC23E1F);
  static const Color statusPreparationBg = Color(0xFFFEF0D7);
  static const Color statusPreparationText = Color(0xFF92400E);
  static const Color statusPreteBg = Color(0xFFE2F3E9);
  static const Color statusPreteText = Color(0xFF14663F);
  static const Color statusTermineeBg = Color(0xFFF1F1F3);
  static const Color statusTermineeText = Color(0xFF6E6E73);

  static const Color etaGrayBg = Color(0xFFF1F1F3);
  static const Color etaGrayText = Color(0xFF6E6E73);
  static const Color etaGreenBg = Color(0xFFE2F3E9);
  static const Color etaGreenText = Color(0xFF14663F);
  static const Color etaAmberBg = Color(0xFFFEF0D7);
  static const Color etaAmberText = Color(0xFF92400E);
  static const Color etaRedBg = Color(0xFFFDE3DE);
  static const Color etaRedText = Color(0xFFB42318);

  static const Color shadow = Color(0x14000000);
}

/// Tabular figures for prices/times (Inter tnum).
const List<FontFeature> tabularFigures = <FontFeature>[
  FontFeature.tabularFigures(),
];

abstract final class DirectoTheme {
  static ThemeData get light {
    const scheme = ColorScheme.light(
      primary: DirectoColors.terracotta,
      onPrimary: Colors.white,
      secondary: DirectoColors.green,
      onSecondary: Colors.white,
      surface: DirectoColors.card,
      onSurface: DirectoColors.ink,
      error: DirectoColors.red,
      outline: DirectoColors.border,
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: DirectoColors.bg,
      canvasColor: DirectoColors.bg,
      dividerColor: DirectoColors.border,
      fontFamily: 'Inter',
      fontFamilyFallback: const <String>[
        'Roboto',
        'SF Pro Text',
        'Segoe UI',
        'Helvetica Neue',
        'Arial',
        'sans-serif',
      ],
      textTheme: const TextTheme(
        displaySmall: TextStyle(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: DirectoColors.ink,
          letterSpacing: -0.5,
        ),
        headlineSmall: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w800,
          color: DirectoColors.ink,
        ),
        titleLarge: TextStyle(
          fontSize: 21,
          fontWeight: FontWeight.w800,
          color: DirectoColors.ink,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: DirectoColors.ink,
        ),
        bodyLarge: TextStyle(fontSize: 16, color: DirectoColors.ink),
        bodyMedium: TextStyle(fontSize: 14.5, color: DirectoColors.ink),
        bodySmall: TextStyle(fontSize: 12.5, color: DirectoColors.secondary),
        labelLarge: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: DirectoColors.ink,
        ),
        labelSmall: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: DirectoColors.faint,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? DirectoColors.green
              : const Color(0xFFE3E3E6),
        ),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: DirectoColors.ink,
        contentTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: DirectoColors.panel,
        hintStyle: const TextStyle(color: DirectoColors.faint),
        labelStyle: const TextStyle(
          color: DirectoColors.secondary,
          fontWeight: FontWeight.w600,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: DirectoColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: DirectoColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: DirectoColors.terracotta,
            width: 1.6,
          ),
        ),
      ),
    );
  }
}
