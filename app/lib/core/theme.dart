import 'package:flutter/material.dart';

/// RGT brand colours + text + number formatting helpers.
class Rgt {
  // Brand palette - sirf teen colours: navy, blue, white
  static const primary = Color(0xFF0F1F3D);      // navy blue (headers, buttons)
  static const primaryDark = Color(0xFF0A1730);
  static const primarySoft = Color(0xFFE8EEF7);
  static const accent = Color(0xFF1F6FD0);       // blue (links, highlights)
  static const accentSoft = Color(0xFFE7F0FC);
  static const white = Color(0xFFFFFFFF);
  static const bg = Color(0xFFF6F8FC);
  static const line = Color(0xFFDCE4F0);
  static const ink = Color(0xFF0F1B2D);
  static const muted = Color(0xFF64748B);
  static const red = Color(0xFFB42318);
  static const redSoft = Color(0xFFFDEAEA);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFEF3C7);
  static const blue = Color(0xFF1D4ED8);
  static const blueSoft = Color(0xFFE8EEFC);
  static const violet = Color(0xFF5B21B6);
  static const violetSoft = Color(0xFFEDE9FE);

  static ThemeData theme() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: accent,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: Colors.transparent,
      fontFamily: 'Roboto',
    );
    return base.copyWith(
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 66,
        indicatorColor: Rgt.primarySoft,
        indicatorShape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 23,
              color: states.contains(WidgetState.selected) ? Rgt.primary : Rgt.muted,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
              fontSize: 10.5,
              letterSpacing: .2,
              fontWeight: states.contains(WidgetState.selected)
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: states.contains(WidgetState.selected) ? Rgt.primary : Rgt.muted,
            )),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.white,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: primary, width: 1.4),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(0, 42),
          side: const BorderSide(color: line),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      dividerTheme: const DividerThemeData(color: line, space: 1, thickness: 1),
    );
  }
}

/// ₹ 1,23,456.50 (Indian grouping)
String money(num? value) {
  final v = (value ?? 0).toDouble();
  final negative = v < 0;
  final fixed = v.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts[0];
  final dec = parts[1];
  String grouped;
  if (whole.length <= 3) {
    grouped = whole;
  } else {
    final last3 = whole.substring(whole.length - 3);
    var rest = whole.substring(0, whole.length - 3);
    final chunks = <String>[];
    while (rest.length > 2) {
      chunks.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) chunks.insert(0, rest);
    grouped = '${chunks.join(',')},$last3';
  }
  final trimmed = dec == '00' ? grouped : '$grouped.$dec';
  return '${negative ? '-' : ''}₹$trimmed';
}

/// "2026-12-01 10:45:00" -> "01/12/26 10:45"
String prettyDateTime(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  try {
    final parts = raw.split(' ');
    final d = parts[0].split('-');
    final time = parts.length > 1 ? parts[1].substring(0, 5) : '';
    return '${d[2]}/${d[1]}/${d[0].substring(2)}${time.isEmpty ? '' : ' $time'}';
  } catch (_) {
    return raw;
  }
}

String prettyDate(String? raw) {
  if (raw == null || raw.isEmpty) return '';
  try {
    final d = raw.split(' ')[0].split('-');
    return '${d[2]}/${d[1]}/${d[0]}';
  } catch (_) {
    return raw;
  }
}

String todayIso() {
  final now = DateTime.now();
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '${now.year}-$m-$d';
}
