import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Directo design system — "clean & bright", kitchen-grade, phone and tablet.
///
/// White cards on a soft grey canvas, one bold orange accent, generous
/// rounding. Large touch targets (>= 56dp), readable at 1m, usable with
/// greasy hands. Every screen must keep the screen awake.
abstract class AppTokens {
  // ---------- Colors ----------
  // "ink*", "*Dark" names are legacy: they now map to the light palette so
  // existing screens stay correct.
  static const Color inkDark = Color(0xFF14161A);
  static const Color inkSurface = Color(0xFFFFFFFF);
  static const Color inkElevated = Color(0xFFF5F6F8);

  static const Color brandOrange = Color(0xFFFF6B1A);
  static const Color brandOrangeSoft = Color(0xFFFFEDE2);
  static const Color brandAmber = Color(0xFFF59E0B);
  static const Color brandRed = Color(0xFFE5484D);
  static const Color brandGreen = Color(0xFF16A34A);
  static const Color brandBlue = Color(0xFF2F6FEB);
  static const Color brandSlate = Color(0xFF64748B);

  static const Color bgDark = Color(0xFFF5F6F8); // app canvas
  static const Color surfaceDark = Color(0xFFFFFFFF); // bars / headers
  static const Color surfaceElevated = Color(0xFFFFFFFF); // cards
  static const Color surfaceBright = Color(0xFFF0F2F5); // inputs / wells / idle chips

  static const Color onSurface = Color(0xFF14161A);
  static const Color onSurfaceHigh = Color(0xFF2B3038);
  static const Color onSurfaceMid = Color(0xFF5B6472);
  static const Color onSurfaceLow = Color(0xFF8C95A3);
  static const Color onSurfaceDisabled = Color(0xFFE6E8EC); // hairlines and borders

  static const Color statusNew = brandOrange;
  static const Color statusPreparing = brandBlue;
  static const Color statusReady = brandGreen;
  static const Color statusDone = brandSlate;
  static const Color statusRejected = brandRed;
  static const Color statusLate = brandRed;
  static const Color statusOffline = brandSlate;
  static const Color statusPaused = Color(0xFFB45309);
  static const Color statusOpen = brandGreen;

  static const Color errorSurface = Color(0xFFFDECEC);
  static const Color warningSurface = Color(0xFFFFF4E5);

  // ---------- Typography scale (sp) ----------
  static const double textDisplay = 32;
  static const double textH1 = 26;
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
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double radiusFull = 999;

  // ---------- Elevation ----------
  static const double elevationLow = 1;
  static const double elevationMd = 2;
  static const double elevationHigh = 4;

  // ---------- Touch targets ----------
  static const double touchMin = 56.0;

  static const Duration animFast = Duration(milliseconds: 180);
  static const Duration animNormal = Duration(milliseconds: 300);

  /// Soft shadow for floating surfaces (cards that need lift, sheets, alerts).
  static List<BoxShadow> get softShadow => [
        BoxShadow(color: const Color(0xFF14161A).withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, 4)),
      ];
}

/// Builds the light theme used everywhere.
ThemeData directoTheme(BuildContext context) {
  // Only the family name comes from google_fonts: its TextTheme helpers target
  // the new material_ui package, which this app hasn't migrated to yet.
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
  );
  final font = base.textTheme;
  final roundedMd = RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd));
  const buttonText = TextStyle(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700, letterSpacing: 0.1);

  return base.copyWith(
    scaffoldBackgroundColor: AppTokens.bgDark,
    colorScheme: const ColorScheme.light(
      surface: AppTokens.surfaceDark,
      surfaceContainerLowest: AppTokens.surfaceElevated,
      surfaceContainerLow: AppTokens.bgDark,
      surfaceContainer: AppTokens.surfaceDark,
      surfaceContainerHigh: AppTokens.surfaceDark,
      surfaceContainerHighest: AppTokens.surfaceBright,
      onSurface: AppTokens.onSurface,
      onSurfaceVariant: AppTokens.onSurfaceMid,
      outline: AppTokens.onSurfaceDisabled,
      outlineVariant: AppTokens.onSurfaceDisabled,
      primary: AppTokens.brandOrange,
      onPrimary: Colors.white,
      primaryContainer: AppTokens.brandOrangeSoft,
      onPrimaryContainer: Color(0xFF7A2E00),
      // Drives the selected pill in the bottom bar, rail and segmented buttons
      secondary: AppTokens.brandOrange,
      onSecondary: Colors.white,
      secondaryContainer: AppTokens.brandOrangeSoft,
      onSecondaryContainer: Color(0xFF7A2E00),
      tertiary: AppTokens.brandBlue,
      error: AppTokens.brandRed,
      onError: Colors.white,
      surfaceTint: Colors.transparent,
    ),
    textTheme: font.copyWith(
      displayLarge: font.displayLarge?.copyWith(fontSize: AppTokens.textDisplay, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
      headlineLarge: font.headlineLarge?.copyWith(fontSize: AppTokens.textH1, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
      headlineMedium: font.headlineMedium?.copyWith(fontSize: AppTokens.textH2, fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
      titleLarge: font.titleLarge?.copyWith(fontSize: AppTokens.textH3, fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
      titleMedium: font.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppTokens.onSurface),
      bodyLarge: font.bodyLarge?.copyWith(fontSize: AppTokens.textBody, color: AppTokens.onSurfaceHigh),
      bodyMedium: font.bodyMedium?.copyWith(fontSize: AppTokens.textBodySmall, color: AppTokens.onSurfaceHigh),
      bodySmall: font.bodySmall?.copyWith(fontSize: AppTokens.textCaption, color: AppTokens.onSurfaceMid),
      labelLarge: font.labelLarge?.copyWith(fontSize: AppTokens.textBody, fontWeight: FontWeight.w700, color: AppTokens.onSurface),
      labelMedium: font.labelMedium?.copyWith(fontSize: AppTokens.textCaption, fontWeight: FontWeight.w600, color: AppTokens.onSurfaceMid),
    ),
    cardTheme: CardThemeData(
      color: AppTokens.surfaceElevated,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        side: const BorderSide(color: AppTokens.onSurfaceDisabled),
      ),
      margin: EdgeInsets.zero,
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTokens.brandOrange,
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl, vertical: AppTokens.spaceMd),
        shape: roundedMd,
        textStyle: buttonText,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppTokens.onSurface,
        side: const BorderSide(color: AppTokens.onSurfaceDisabled, width: 1.5),
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceXl, vertical: AppTokens.spaceMd),
        shape: roundedMd,
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppTokens.brandOrange,
        minimumSize: const Size(AppTokens.touchMin, AppTokens.touchMin),
        padding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg, vertical: AppTokens.spaceMd),
        shape: roundedMd,
        textStyle: buttonText,
      ),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppTokens.onSurface,
      foregroundColor: Colors.white,
      elevation: 2,
      shape: StadiumBorder(),
      extendedTextStyle: buttonText,
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppTokens.surfaceBright,
      selectedColor: AppTokens.onSurface,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: AppTokens.onSurfaceHigh),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        side: const WidgetStatePropertyAll(BorderSide(color: AppTokens.onSurfaceDisabled, width: 1.5)),
        textStyle: const WidgetStatePropertyAll(TextStyle(fontWeight: FontWeight.w700, fontSize: AppTokens.textBodySmall)),
        backgroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTokens.onSurface : AppTokens.surfaceElevated),
        foregroundColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppTokens.onSurfaceHigh),
        iconColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : AppTokens.onSurfaceMid),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppTokens.surfaceDark,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppTokens.brandOrangeSoft,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontSize: AppTokens.textCaption,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w800 : FontWeight.w600,
            color: s.contains(WidgetState.selected) ? AppTokens.onSurface : AppTokens.onSurfaceMid,
          )),
      iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected) ? AppTokens.brandOrange : AppTokens.onSurfaceMid,
          )),
    ),
    navigationRailTheme: const NavigationRailThemeData(
      backgroundColor: AppTokens.surfaceDark,
      indicatorColor: AppTokens.brandOrangeSoft,
      selectedIconTheme: IconThemeData(color: AppTokens.brandOrange),
      unselectedIconTheme: IconThemeData(color: AppTokens.onSurfaceMid),
      selectedLabelTextStyle: TextStyle(fontSize: AppTokens.textCaption, fontWeight: FontWeight.w800, color: AppTokens.onSurface),
      unselectedLabelTextStyle: TextStyle(fontSize: AppTokens.textCaption, fontWeight: FontWeight.w600, color: AppTokens.onSurfaceMid),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppTokens.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusLg)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppTokens.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: AppTokens.surfaceElevated,
      surfaceTintColor: Colors.transparent,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppTokens.onSurface,
      contentTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? AppTokens.brandGreen : AppTokens.onSurfaceDisabled),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppTokens.surfaceBright,
      contentPadding: const EdgeInsets.symmetric(horizontal: AppTokens.spaceLg, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radiusMd), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: const BorderSide(color: AppTokens.brandOrange, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        borderSide: const BorderSide(color: AppTokens.brandRed, width: 1.5),
      ),
      labelStyle: const TextStyle(color: AppTokens.onSurfaceMid, fontSize: AppTokens.textBodySmall),
      hintStyle: const TextStyle(color: AppTokens.onSurfaceLow, fontSize: AppTokens.textBody),
      errorStyle: const TextStyle(color: AppTokens.brandRed, fontSize: AppTokens.textCaption),
    ),
    dividerTheme: const DividerThemeData(color: AppTokens.onSurfaceDisabled, space: 1, thickness: 1),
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
