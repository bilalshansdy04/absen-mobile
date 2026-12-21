import 'package:flutter/material.dart';

import 'branding.dart';

class AppTheme {
  static const ink = Color(0xFF17233B);
  static const muted = Color(0xFF65738C);
  static const line = Color(0xFFE5EAF1);

  static ThemeData light({bool dark = false}) {
    final brand = Branding.instance;
    final ink = dark ? const Color(0xfff1f5ff) : AppTheme.ink;
    final muted = dark ? const Color(0xffb8c4da) : AppTheme.muted;
    final surface = dark ? const Color(0xff192239) : Colors.white;
    final line = dark ? const Color(0xff35405b) : AppTheme.line;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: brand.primary,
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          primary: brand.primary,
          onPrimary: Colors.white,
          surface: surface,
          onSurface: ink,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: dark
          ? const Color(0xff0c1221)
          : brand.background,
      fontFamily: 'Manrope',
      textTheme: TextTheme(
        headlineLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.9,
          color: ink,
        ),
        headlineSmall: TextStyle(
          fontSize: 23,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: ink,
        ),
        titleLarge: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
        bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: ink),
        bodySmall: TextStyle(fontSize: 12, height: 1.4, color: muted),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: ink,
        centerTitle: false,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: line),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(54),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: brand.primary, width: 1.5),
        ),
      ),
    );
  }
}
