import 'package:flutter/material.dart';

/// Directo design system v2 (2026-12-28 redesign).
/// 8px spacing, 10-16 radius, semantic status, Inter.
/// Colors resolve through [DirectoColors.dark] so legacy call
/// sites follow light/dark; new code may use colorScheme too.
abstract final class DirectoColors {
  static bool dark = false;
  static Color get bg => dark ? const Color(0xFF0F1013) : const Color(0xFFF7F8FA);
  static Color get panel => dark ? const Color(0xFF1B1D22) : const Color(0xFFEFF1F4);
  static Color get card => dark ? const Color(0xFF17191E) : Colors.white;
  static Color get border => dark ? const Color(0xFF2A2D34) : const Color(0xFFE4E6EB);
  static Color get ink => dark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B);
  static Color get secondary => dark ? const Color(0xFFA1A1AA) : const Color(0xFF71717A);
  static Color get faint => dark ? const Color(0xFF71717A) : const Color(0xFFA1A1AA);
  static const Color terracotta = Color(0xFFF4511E); // Mono pack ember
  static const Color orange = terracotta;
  static const Color charcoal = Color(0xFF201F1D);
  static const Color accept = green;
  static const Color selected = charcoal;
  static Color get terracottaSoftBorder => dark ? const Color(0xFF7A2E1B) : const Color(0xFFFFC4B2);
  static const Color green = Color(0xFF15803D);
  static const Color red = Color(0xFFDC2626);
  static const Color blue = Color(0xFF2563EB);
  static const Color amber = Color(0xFFD97706);
  static Color get warnBg => dark ? const Color(0xFF3A2A08) : const Color(0xFFFFF7E0);
  static Color get warnBorder => dark ? const Color(0xFF8A6508) : const Color(0xFFF2C94C);
  static Color get warnText => dark ? const Color(0xFFFCD34D) : const Color(0xFF7A5200);
  static const Color uberBg = Color(0xFF000000);
  static const Color uberText = Colors.white;
  static const Color deliverooBg = Color(0xFF00CCBC);
  static const Color deliverooText = Color(0xFF00332E);
  static Color get statusNouvelleBg => dark ? const Color(0xFF172554) : const Color(0xFFDBEAFE);
  static Color get statusNouvelleText => dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8);
  static Color get statusPreparationBg => dark ? const Color(0xFF3A2A08) : const Color(0xFFFEF3C7);
  static Color get statusPreparationText => dark ? const Color(0xFFFCD34D) : const Color(0xFF92400E);
  static Color get statusPreteBg => dark ? const Color(0xFF052E1B) : const Color(0xFFDCFCE7);
  static Color get statusPreteText => dark ? const Color(0xFF86EFAC) : const Color(0xFF166534);
  static Color get statusTermineeBg => panel;
  static Color get statusTermineeText => secondary;
  static Color get etaGrayBg => panel;
  static Color get etaGrayText => secondary;
  static Color get etaGreenBg => statusPreteBg;
  static Color get etaGreenText => statusPreteText;
  static Color get etaAmberBg => statusPreparationBg;
  static Color get etaAmberText => statusPreparationText;
  static Color get etaRedBg => dark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2);
  static Color get etaRedText => dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C);
  static Color get shadow => dark ? const Color(0x66000000) : const Color(0x12000000);
}

abstract final class DirectoSpacing {
  static const double xs = 4, sm = 8, md = 16, lg = 24, xl = 32;
  static const double radius = 14, radiusSmall = 10, touch = 48;
}

const List<FontFeature> tabularFigures = <FontFeature>[FontFeature.tabularFigures()];

abstract final class DirectoTheme {
  static ThemeData get light => _build(false);
  static ThemeData get dark => _build(true);
  static ThemeData _build(bool isDark) {
    // Explicit palette: MaterialApp builds both themes, so the
    // DirectoColors.dark flag (set in main from resolved brightness)
    // must not leak into ThemeData construction.
    final inkC = isDark ? Color(0xFFF4F4F5) : Color(0xFF18181B);
    final secC = isDark ? Color(0xFFA1A1AA) : Color(0xFF71717A);
    final faintC = isDark ? Color(0xFF71717A) : Color(0xFFA1A1AA);
    final bgC = isDark ? Color(0xFF0E0F12) : Color(0xFFF7F8FA);
    final cardC = isDark ? Color(0xFF17191E) : Colors.white;
    final borderC = isDark ? Color(0xFF2A2D34) : Color(0xFFE4E6EB);
    final scheme = ColorScheme(
      brightness: isDark ? Brightness.dark : Brightness.light,
      primary: DirectoColors.terracotta, onPrimary: Colors.white,
      secondary: DirectoColors.charcoal, onSecondary: Colors.white,
      error: DirectoColors.red, onError: Colors.white,
      surface: isDark ? Color(0xFF17191E) : Colors.white, onSurface: isDark ? Color(0xFFF4F4F5) : Color(0xFF18181B),
      outline: isDark ? Color(0xFF2A2D34) : Color(0xFFE4E6EB),
    );
    TextStyle t(double s, FontWeight w, Color c, {double? ls, double? h}) =>
        TextStyle(fontSize: s, fontWeight: w, color: c, letterSpacing: ls, height: h, fontFeatures: tabularFigures);
    return ThemeData(
      useMaterial3: true, brightness: scheme.brightness, colorScheme: scheme,
      scaffoldBackgroundColor: bgC, canvasColor: bgC,
      dividerColor: borderC, fontFamily: 'Inter',
      fontFamilyFallback: const ['Roboto', 'SF Pro Text', 'Segoe UI', 'sans-serif'],
      textTheme: TextTheme(
        displaySmall: t(34, FontWeight.w700, inkC, ls: -0.8),
        headlineSmall: t(26, FontWeight.w700, inkC, ls: -0.5),
        titleLarge: t(21, FontWeight.w700, inkC, ls: -0.3),
        titleMedium: t(17, FontWeight.w600, inkC),
        bodyLarge: t(16, FontWeight.w400, inkC, h: 1.4),
        bodyMedium: t(14.5, FontWeight.w400, inkC, h: 1.4),
        bodySmall: t(12.5, FontWeight.w500, secC),
        labelLarge: t(15, FontWeight.w600, inkC),
        labelSmall: t(11.5, FontWeight.w700, faintC, ls: 0.6),
      ),
      cardTheme: CardThemeData(color: cardC, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderC))),
      filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
      outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52), foregroundColor: inkC,
        side: BorderSide(color: borderC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? DirectoColors.green : borderC),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent)),
      chipTheme: ChipThemeData(
        backgroundColor: cardC, selectedColor: DirectoColors.charcoal,
        disabledColor: borderC, checkmarkColor: Colors.white,
        labelStyle: TextStyle(color: inkC, fontWeight: FontWeight.w600),
        secondaryLabelStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        side: BorderSide(color: borderC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      segmentedButtonTheme: SegmentedButtonThemeData(style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? DirectoColors.charcoal : cardC),
        foregroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? Colors.white : secC),
        side: WidgetStateProperty.all(BorderSide(color: borderC)),
        minimumSize: WidgetStateProperty.all(const Size(48, 48)))),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFFF4F4F5) : const Color(0xFF18181B),
        contentTextStyle: TextStyle(color: isDark ? Colors.black : Colors.white, fontSize: 15, fontWeight: FontWeight.w600),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: cardC,
        hintStyle: TextStyle(color: faintC),
        labelStyle: TextStyle(color: secC, fontWeight: FontWeight.w500),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderC)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: borderC)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: DirectoColors.terracotta, width: 1.6))),
      dialogTheme: DialogThemeData(backgroundColor: cardC,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
      popupMenuTheme: PopupMenuThemeData(color: cardC,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
    );
  }
}

abstract final class DirectoMotion {
  static Duration duration(BuildContext context, [int ms = 200]) =>
      MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : Duration(milliseconds: ms.clamp(150, 250));
  static const Curve curve = Curves.easeOutCubic;
}
