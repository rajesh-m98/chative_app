import 'package:flutter/material.dart';

/// Exact color palette from static/style.css for CHATIVE.
class ChativeColors {
  static const Color bgMain = Color(0xFF121418);
  static const Color bgGradientTop = Color(0xFF252A34);
  static const Color bgGradientMid = Color(0xFF1A1D24);
  static const Color bgSidebar = Color(0xFF181B22);
  static const Color bgCard = Color(0xF01A1E26);
  static const Color bgInput = Color(0xFF1F232B);
  static const Color bgInputFocus = Color(0xFF252B35);
  static const Color bgUserBubble = Color(0xFF252A34);
  static const Color bgCode = Color(0xFF14171E);

  static const Color textPrimary = Color(0xFFF4F4F6);
  static const Color textSecondary = Color(0xFFA1A7B5);
  static const Color textMuted = Color(0xFF6B7280);

  static const Color borderSubtle = Color(0x1FFFFFFF);
  static const Color borderInput = Color(0x24FFFFFF);

  static const Color accent = Color(0xFF10A37F);
  static const Color accentHover = Color(0xFF0D8A6A);
  static const Color accentSubtle = Color(0x2410A37F);
  static const Color statusGreen = Color(0xFF10B981);
  static const Color errorRed = Color(0xFFEF4444);
  static const Color warningAmber = Color(0xFFF59E0B);

  static const List<Color> chartPalette = [
    Color(0xFF10A37F),
    Color(0xFF3B82F6),
    Color(0xFFF59E0B),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];
}

ThemeData buildChativeTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: ChativeColors.bgMain,
    colorScheme: const ColorScheme.dark(
      primary: ChativeColors.accent,
      secondary: ChativeColors.statusGreen,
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
        borderSide: const BorderSide(color: ChativeColors.accent, width: 1.4),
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
    dividerColor: ChativeColors.borderSubtle,
  );
}
