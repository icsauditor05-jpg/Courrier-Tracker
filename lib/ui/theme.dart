import 'package:flutter/material.dart';

/// Samsung One UI look: soft grey canvas, big rounded white cards, pill buttons,
/// large collapsing titles, rounded icons, true-black dark mode.
class OneUi {
  static const blue = Color(0xFF3E91FF);
  static const green = Color(0xFF2BB673);
  static const orange = Color(0xFFF59E0B);
  static const red = Color(0xFFE5484D);

  static const double radius = 28; // cards
  static const double radiusSmall = 20; // fields, tiles

  static Color canvas(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? Colors.black : const Color(0xFFF6F6F6);
  static Color card(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF1C1C1E) : Colors.white;
  static Color soft(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF2A2A2D) : const Color(0xFFF0F2F5);
  static Color muted(BuildContext c) => Theme.of(c).brightness == Brightness.dark ? const Color(0xFF9A9AA0) : const Color(0xFF6B7280);

  static ThemeData theme(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(seedColor: blue, brightness: b).copyWith(
      primary: blue,
      onPrimary: Colors.white,
      surface: dark ? const Color(0xFF1C1C1E) : Colors.white,
    );
    final canvasColor = dark ? Colors.black : const Color(0xFFF6F6F6);
    final fieldFill = dark ? const Color(0xFF2A2A2D) : const Color(0xFFF0F2F5);
    OutlineInputBorder border([Color? c]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: c == null ? BorderSide.none : BorderSide(color: c, width: 1.6),
        );
    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvasColor,
      fontFamilyFallback: const ['Segoe UI', 'Roboto', 'Arial'],
      appBarTheme: AppBarTheme(
        backgroundColor: canvasColor,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: dark ? Colors.white : const Color(0xFF111111)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        border: border(),
        enabledBorder: border(),
        focusedBorder: border(blue),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        labelStyle: TextStyle(color: dark ? const Color(0xFF9A9AA0) : const Color(0xFF6B7280)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? const Color(0xFF111113) : Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: blue.withValues(alpha: dark ? 0.35 : 0.14),
        indicatorShape: const StadiumBorder(),
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: canvasColor,
        indicatorColor: blue.withValues(alpha: dark ? 0.35 : 0.14),
        indicatorShape: const StadiumBorder(),
        selectedLabelTextStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
        unselectedLabelTextStyle: const TextStyle(fontSize: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: const StadiumBorder(), textStyle: const TextStyle(fontWeight: FontWeight.w600)),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide.none,
        backgroundColor: fieldFill,
        selectedColor: blue.withValues(alpha: dark ? 0.4 : 0.16),
        labelStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
      dividerTheme: DividerThemeData(color: dark ? const Color(0xFF2C2C2E) : const Color(0xFFE8EAEE), space: 1, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        backgroundColor: dark ? const Color(0xFF1C1C1E) : Colors.white,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: dark ? const Color(0xFF1C1C1E) : Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        shape: StadiumBorder(),
        elevation: 2,
      ),
    );
  }
}
