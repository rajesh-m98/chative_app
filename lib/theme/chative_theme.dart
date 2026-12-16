import 'package:flutter/material.dart';

/// Slate-navy & SAP sky-blue palette matching the CHATIVE webview.
class ChativeColors {
  static const Color bgMain = Color(0xFF0B0F14);
  static const Color bgGradientTop = Color(0xFF141D29);
  static const Color bgGradientMid = Color(0xFF0E141D);
  static const Color bgSidebar = Color(0xFF11161E);
  static const Color bgCard = Color(0xFF151C25);
  static const Color bgCardHover = Color(0xFF1A222D);
  static const Color bgInput = Color(0xFF1B232E);
  static const Color bgInputFocus = Color(0xFF212B38);
  static const Color bgUserBubble = Color(0xFF1C2736);
  static const Color bgCode = Color(0xFF0F141B);

  static const Color textPrimary = Color(0xFFF3F6FA);
  static const Color textSecondary = Color(0xFF9AA5B4);
  static const Color textMuted = Color(0xFF647182);

  static const Color borderSubtle = Color(0x1A94A3B8);
  static const Color borderInput = Color(0x2694A3B8);

  static const Color accent = Color(0xFF3699E8);
  static const Color accentLight = Color(0xFF56B0F5);
  static const Color accentHover = Color(0xFF2682CC);
  static const Color accentSubtle = Color(0x223699E8);
  static const Color badgeBg = Color(0xFF132539);
  static const Color badgeBorder = Color(0x473699E8);
  static const Color statusOnline = Color(0xFF38BDF8);
  static const Color statusGreen = Color(0xFF38BDF8);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color warningAmber = Color(0xFFF59E0B);

  static const List<Color> chartPalette = [
    Color(0xFF3699E8),
    Color(0xFF60A5FA),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];

  static List<BoxShadow> get cardShadow => [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.42),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
        BoxShadow(
          color: accent.withValues(alpha: 0.08),
          blurRadius: 20,
          spreadRadius: 0,
        ),
      ];

  static List<BoxShadow> get blueGlowShadow => [
        BoxShadow(
          color: accent.withValues(alpha: 0.24),
          blurRadius: 16,
          spreadRadius: 0,
        ),
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.35),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ];
}

ThemeData buildChativeTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ChativeColors.bgMain,
    colorScheme: const ColorScheme.dark(
      primary: ChativeColors.accent,
      secondary: ChativeColors.statusOnline,
      surface: ChativeColors.bgCard,
      error: ChativeColors.errorRed,
      onPrimary: Colors.white,
      onSurface: ChativeColors.textPrimary,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ChativeColors.bgSidebar,
      foregroundColor: ChativeColors.textPrimary,
      elevation: 0,
      centerTitle: false,
      surfaceTintColor: Colors.transparent,
    ),
    drawerTheme: const DrawerThemeData(
      backgroundColor: ChativeColors.bgSidebar,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ChativeColors.bgInput,
      hintStyle: const TextStyle(color: ChativeColors.textMuted),
      labelStyle: const TextStyle(color: ChativeColors.textSecondary),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChativeColors.borderInput),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChativeColors.accent, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChativeColors.errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ChativeColors.errorRed),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: ChativeColors.accent,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: ChativeColors.bgCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: ChativeColors.borderInput),
      ),
      titleTextStyle: const TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: ChativeColors.textPrimary,
      ),
      contentTextStyle: const TextStyle(
        fontSize: 13.5,
        color: ChativeColors.textSecondary,
        height: 1.4,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: ChativeColors.bgInputFocus,
      contentTextStyle: const TextStyle(color: ChativeColors.textPrimary, fontSize: 13),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ChativeColors.borderInput),
      ),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: ChativeColors.bgSidebar,
      surfaceTintColor: Colors.transparent,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: ChativeColors.bgCard,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: ChativeColors.borderInput),
      ),
      textStyle: const TextStyle(color: ChativeColors.textPrimary, fontSize: 13.5),
    ),
    dividerColor: ChativeColors.borderSubtle,
  );
}
