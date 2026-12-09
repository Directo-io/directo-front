import 'package:flutter/material.dart';

/// Directo design system — kitchen-grade, tablet-first (landscape).
///
/// Light, calm, uncluttered. Large touch targets (>= 56dp), readable at 1m,
/// usable with greasy hands. Every screen must keep the screen awake.
abstract class AppTokens {
  // ---------- Colors (light) ----------
  // "ink*" tokens keep their legacy names but now map to dark-on-light values
  // so existing screens stay correct.
  static const Color inkDark = Color(0xFF1A1D21);
  static const Color inkSurface = Color(0xFFFFFFFF);
  static const Color inkElevated = Color(0xFFF4F5F7);

  static const Color brandOrange = Color(0xFFEF6C00);
  static const Color brandAmber = Color(0xFFFFB300);
  static const Color brandRed = Color(0xFFD32F2F);
  static const Color brandGreen = Color(0xFF2E7D32);
  static const Color brandBlue = Color(0xFF1565C0);
  static const Color brandSlate = Color(0xFF546E7A);

  static const Color bgDark = Color(0xFFF2F4F7); // app background
  static const Color surfaceDark = Color(0xFFFFFFFF); // bars / headers
  static const Color surfaceElevated = Color(0xFFFFFFFF); // cards
  static const Color surfaceBright = Color(0xFFEDF0F4); // inputs / wells

  static const Color onSurface = Color(0xFF1A1D21);
  static const Color onSurfaceHigh = Color(0xFF33383F);
  static const Color onSurfaceMid = Color(0xFF5A6472);
  static const Color onSurfaceLow = Color(0xFF8A94A3);
  static const Color onSurfaceDisabled = Color(0xFFD3D8E0);

  static const Color statusNew = Color(0xFFEF6C00);
  static const Color statusPreparing = Color(0xFF1565C0);
  static const Color statusReady = Color(0xFF2E7D32);
  static const Color statusDone = Color(0xFF546E7A);
  static const Color statusRejected = Color(0xFFD32F2F);
  static const Color statusLate = Color(0xFFD32F2F);
  static const Color statusOffline = Color(0xFF546E7A);
  static const Color statusPaused = Color(0xFFA1887F);
  static const Color statusOpen = Color(0xFF2E7D32);

  static const Color errorSurface = Color(0xFFFDECEA);
  static const Color warningSurface = Color(0xFFFFF3E0);

  // ---------- Typography scale (sp) ----------
  static const double textDisplay = 32;
  static const double textH1 = 24;
  static const double textH2 = 20;
  static const double textH3 = 18;
  static const double textBody = 16;
  static const double textBodySmall = 14;
  static const double textCaption = 12;
  static const double textCaptionSmall = 11;

  // ---------- Spacing ----------
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 20;
  static const double spaceXxl = 24;
  static const double spaceGutter = 24;

  // ---------- Radii ----------
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusFull = 28;

  // ---------- Elevation ----------
  static const double elevationLow = 1;
  static const double elevationMd = 2;
  static const double elevationHigh = 4;

  // ---------- Touch targets ----------
  static const double touchMin = 56.0;

  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration animNormal = Duration(milliseconds: 300);
}

/// Builds a light, calm theme suitable for a bright restaurant kitchen.
ThemeData directoTheme(BuildContext context) {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppTokens.bgDark,
    colorScheme: const ColorScheme.light(
      background: AppTokens.bgDark,
      surface: AppTokens.surfaceDark,
      surfaceContainerHighest: AppTokens.surfaceElevated,
      primary: AppTokens.brandOrange,
      onPrimary: Colors.white,
      secondary: AppTokens.brandAmber,
      onSecondary: AppTokens.inkDark,
      tertiary: AppTokens.brandBlue,
      error: AppTokens.brandRed,
      onError: Colors.white,
      surfaceBright: AppTokens.surfaceBright,
    ),
    cardTheme: CardThemeData(
      color: AppTokens.surfaceElevated,
      elevation: AppTokens.elevationMd,
      shadowColor: Colors.black.withValues(alpha: 0.12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusLg))),
      margin: EdgeInsets.zero,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTokens.brandOrange,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl, vertical: AppTokens.spaceMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd))),
        textStyle: const TextStyle(
          fontSize: AppTokens.textBody,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.5,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTokens.onSurfaceHigh,
        side: const BorderSide(color: AppTokens.onSurfaceDisabled, width: 1.5),
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl, vertical: AppTokens.spaceMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd))),
        textStyle: const TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppTokens.brandOrange,
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg, vertical: AppTokens.spaceMd),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd))),
        textStyle: const TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppTokens.surfaceBright,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg, vertical: AppTokens.spaceMd),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd)),
        borderSide: const BorderSide(color: AppTokens.onSurfaceDisabled, width: 1.5),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd)),
        borderSide: const BorderSide(color: AppTokens.onSurfaceDisabled, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd)),
        borderSide: const BorderSide(color: AppTokens.brandOrange, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppTokens.radiusMd)),
        borderSide: const BorderSide(color: AppTokens.brandRed, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
      hintStyle: const TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textBody),
      errorStyle: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textCaption),
    ),
    dividerTheme: const DividerThemeData(
      color: AppTokens.onSurfaceDisabled,
      space: 1,
      thickness: 1,
    ),
    textTheme: const TextTheme(
      displayLarge: TextStyle(fontSize: AppTokens.textDisplay, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
      headlineLarge: TextStyle(fontSize: AppTokens.textH1, fontWeight: FontWeight.w700, color: AppTokens.onSurface),
      headlineMedium: TextStyle(fontSize: AppTokens.textH2, fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
      titleLarge: TextStyle(fontSize: AppTokens.textH3, fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
      bodyLarge: TextStyle(fontSize: AppTokens.textBody, color: AppTokens.onSurfaceHigh),
      bodyMedium: TextStyle(fontSize: AppTokens.textBodySmall, color: AppTokens.onSurfaceHigh),
      labelLarge: TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w600, color: AppTokens.onSurface),
      labelMedium: TextStyle(fontSize: AppTokens.textCaption, color: AppTokens.onSurfaceMid),
      bodySmall: TextStyle(fontSize: AppTokens.textCaption, color: AppTokens.onSurfaceLow),
    ),
  );
}

/// Convenience color accessors used across the app (never hardcode raw colors).
class AppColors {
  const AppColors._();
  static Color ink(BuildContext context) => AppTokens.inkDark;
  static Color brand(BuildContext context) => AppTokens.brandOrange;
  static Color amber(BuildContext context) => AppTokens.brandAmber;
  static Color red(BuildContext context) => AppTokens.brandRed;
  static Color green(BuildContext context) => AppTokens.brandGreen;
  static Color blue(BuildContext context) => AppTokens.brandBlue;
  static Color slate(BuildContext context) => AppTokens.brandSlate;
  static Color surface(BuildContext context) => AppTokens.surfaceDark;
  static Color elevated(BuildContext context) => AppTokens.surfaceElevated;
  static Color bright(BuildContext context) => AppTokens.surfaceBright;
  static Color onSurface(BuildContext context) => AppTokens.onSurface;
  static Color onSurfaceHigh(BuildContext context) => AppTokens.onSurfaceHigh;
  static Color onSurfaceMid(BuildContext context) => AppTokens.onSurfaceMid;
  static Color onSurfaceLow(BuildContext context) => AppTokens.onSurfaceLow;
  static Color onSurfaceDisabled(BuildContext context) => AppTokens.onSurfaceDisabled;

  static Color status(Color statusColor, BuildContext context) => statusColor;
}

class AppSpacing {
  const AppSpacing._();
  static double xs(BuildContext context) => AppTokens.spaceXs;
  static double sm(BuildContext context) => AppTokens.spaceSm;
  static double md(BuildContext context) => AppTokens.spaceMd;
  static double lg(BuildContext context) => AppTokens.spaceLg;
  static double xl(BuildContext context) => AppTokens.spaceXl;
  static double xxl(BuildContext context) => AppTokens.spaceXxl;
  static double gutter(BuildContext context) => AppTokens.spaceGutter;
}

class AppRadius {
  const AppRadius._();
  static double sm(BuildContext context) => AppTokens.radiusSm;
  static double md(BuildContext context) => AppTokens.radiusMd;
  static double lg(BuildContext context) => AppTokens.radiusLg;
  static double full(BuildContext context) => AppTokens.radiusFull;
}

class AppTypography {
  const AppTypography._();
  static double display(BuildContext context) => AppTokens.textDisplay;
  static double h1(BuildContext context) => AppTokens.textH1;
  static double h2(BuildContext context) => AppTokens.textH2;
  static double h3(BuildContext context) => AppTokens.textH3;
  static double body(BuildContext context) => AppTokens.textBody;
  static double bodySmall(BuildContext context) => AppTokens.textBodySmall;
  static double caption(BuildContext context) => AppTokens.textCaption;
}
