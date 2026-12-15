import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Samsung One UI look. Both a light and a dark palette are defined explicitly (not derived),
/// so text, cards and fields keep enough contrast in either mode.
class OneUi {
  static const blue = Color(0xFF2F7BFF);
  static const green = Color(0xFF1FA463);
  static const orange = Color(0xFFF59E0B);
  static const red = Color(0xFFE5484D);

  static const double radius = 28; // cards
  static const double radiusSmall = 20; // fields, tiles

  // ---- light palette
  static const _lCanvas = Color(0xFFE9EDF3);
  static const _lCard = Colors.white;
  static const _lSoft = Color(0xFFE6EBF3);
  static const _lField = Color(0xFFF3F5F9);
  static const _lBorder = Color(0xFFD3DAE6);
  static const _lInk = Color(0xFF111827);
  static const _lMuted = Color(0xFF4B5563);

  // ---- dark palette
  static const _dCanvas = Color(0xFF000000);
  static const _dCard = Color(0xFF1C1C1E);
  static const _dSoft = Color(0xFF2A2A2D);
  static const _dBorder = Color(0xFF2C2C2E);
  static const _dInk = Color(0xFFFFFFFF);
  static const _dMuted = Color(0xFFA1A1A8);

  static bool dark(BuildContext c) => Theme.of(c).brightness == Brightness.dark;
  static Color canvas(BuildContext c) => dark(c) ? _dCanvas : _lCanvas;
  static Color card(BuildContext c) => dark(c) ? _dCard : _lCard;
  static Color soft(BuildContext c) => dark(c) ? _dSoft : _lSoft;
  static Color muted(BuildContext c) => dark(c) ? _dMuted : _lMuted;
  static Color border(BuildContext c) => dark(c) ? _dBorder : _lBorder;
  static Color ink(BuildContext c) => dark(c) ? _dInk : _lInk;

  /// Colour to use for TEXT or ICONS drawn in [base]: unchanged in dark mode, darkened in light mode
  /// so that e.g. orange or green stays readable on a pale tinted background.
  static Color tone(BuildContext c, Color base) {
    if (dark(c)) return base;
    final h = HSLColor.fromColor(base);
    return h.withLightness(math.min(h.lightness, 0.33)).toColor();
  }

  static ThemeData theme(Brightness b) {
    final dk = b == Brightness.dark;
    final canvas = dk ? _dCanvas : _lCanvas;
    final card = dk ? _dCard : _lCard;
    final ink = dk ? _dInk : _lInk;
    final muted = dk ? _dMuted : _lMuted;
    final border = dk ? _dBorder : _lBorder;
    final field = dk ? _dSoft : _lField;

    final scheme = ColorScheme(
      brightness: b,
      primary: blue,
      onPrimary: Colors.white,
      secondary: blue,
      onSecondary: Colors.white,
      error: red,
      onError: Colors.white,
      surface: card,
      onSurface: ink,
      onSurfaceVariant: muted,
      outline: border,
      outlineVariant: border,
      surfaceContainerHighest: dk ? _dSoft : _lSoft,
      surfaceContainerHigh: dk ? _dSoft : _lSoft,
      surfaceContainer: card,
      surfaceContainerLow: card,
      surfaceContainerLowest: card,
      primaryContainer: blue.withValues(alpha: dk ? 0.35 : 0.16),
      onPrimaryContainer: dk ? Colors.white : const Color(0xFF0B3A99),
      secondaryContainer: blue.withValues(alpha: dk ? 0.35 : 0.16),
      onSecondaryContainer: dk ? Colors.white : const Color(0xFF0B3A99),
    );

    OutlineInputBorder inputBorder(Color c, double w) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusSmall),
          borderSide: BorderSide(color: c, width: w),
        );

    final base = ThemeData(brightness: b, useMaterial3: true, colorScheme: scheme);
    final text = base.textTheme.apply(bodyColor: ink, displayColor: ink, fontFamilyFallback: const ['Segoe UI', 'Roboto', 'Arial']);

    return base.copyWith(
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      textTheme: text,
      primaryTextTheme: text,
      iconTheme: IconThemeData(color: ink),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: ink),
        actionsIconTheme: IconThemeData(color: ink),
        // status bar icons must contrast with the page: dark icons on light, light icons on dark
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: dk ? Brightness.light : Brightness.dark,
          statusBarBrightness: dk ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: canvas,
          systemNavigationBarIconBrightness: dk ? Brightness.light : Brightness.dark,
        ),
        titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: field,
        border: inputBorder(border, 1),
        enabledBorder: inputBorder(border, 1),
        focusedBorder: inputBorder(blue, 2),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        labelStyle: TextStyle(color: muted),
        floatingLabelStyle: const TextStyle(color: blue, fontWeight: FontWeight.w600),
        hintStyle: TextStyle(color: muted.withValues(alpha: .8)),
        prefixIconColor: muted,
        suffixIconColor: muted,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        indicatorColor: blue.withValues(alpha: dk ? 0.35 : 0.16),
        indicatorShape: const StadiumBorder(),
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? blue : muted, size: 25),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => TextStyle(fontSize: 12, fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500, color: s.contains(WidgetState.selected) ? ink : muted),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 50),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          shape: const StadiumBorder(),
          foregroundColor: ink,
          side: BorderSide(color: dk ? const Color(0xFF3A3A3E) : const Color(0xFFB8C2D3), width: 1.2),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: const StadiumBorder(),
          foregroundColor: dk ? blue : const Color(0xFF1D5FD8),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: ink)),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: BorderSide(color: border),
        backgroundColor: dk ? _dSoft : _lSoft,
        selectedColor: blue.withValues(alpha: dk ? 0.4 : 0.2),
        checkmarkColor: dk ? Colors.white : const Color(0xFF0B3A99),
        labelStyle: TextStyle(fontWeight: FontWeight.w600, color: ink),
        iconTheme: IconThemeData(color: ink),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.white : (dk ? const Color(0xFFB0B0B8) : const Color(0xFF6B7280))),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? blue : (dk ? const Color(0xFF3A3A3E) : const Color(0xFFD3DAE6))),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.transparent : (dk ? const Color(0xFF55555B) : const Color(0xFF9AA5B8))),
      ),
      listTileTheme: ListTileThemeData(textColor: ink, iconColor: muted, subtitleTextStyle: TextStyle(color: muted, fontSize: 13)),
      dividerTheme: DividerThemeData(color: border, space: 1, thickness: 1),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: dk ? const Color(0xFF3A3A3E) : const Color(0xFF1F2937),
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: ink),
        contentTextStyle: TextStyle(fontSize: 15, color: ink),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        shape: StadiumBorder(),
        elevation: 3,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: blue),
    );
  }
}
