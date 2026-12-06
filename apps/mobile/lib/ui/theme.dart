import 'package:material_ui/material_ui.dart';

class FlickColors {
  static const background = Color(0xFF090B12);
  static const background2 = Color(0xFF0D101B);
  static const surface = Color(0xFF121624);
  static const surface2 = Color(0xFF191E2D);
  static const lavender = Color(0xFFA99BFF);
  static const lavenderBright = Color(0xFFC6BAFF);
  static const mint = Color(0xFF8DE2C3);
  static const rose = Color(0xFFFF91B5);
  static const gold = Color(0xFFFFD58A);
  static const text = Color(0xFFF7F5FC);
  static const muted = Color(0xFF9297A8);
  static const line = Color(0x28FFFFFF);
}

class FlickTheme {
  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: FlickColors.background,
        colorScheme: const ColorScheme.dark(
          primary: FlickColors.lavender,
          secondary: FlickColors.mint,
          surface: FlickColors.surface,
          onSurface: FlickColors.text,
          onPrimary: FlickColors.background,
        ),
        fontFamily: 'Inter',
        textTheme: const TextTheme(
          headlineLarge: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              letterSpacing: -1.4,
              color: FlickColors.text,
              height: 1.05),
          headlineMedium: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
              color: FlickColors.text),
          titleLarge: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: FlickColors.text),
          titleMedium: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: FlickColors.text),
          bodyLarge:
              TextStyle(fontSize: 15, height: 1.5, color: FlickColors.text),
          bodyMedium:
              TextStyle(fontSize: 13, height: 1.45, color: FlickColors.muted),
          labelLarge: TextStyle(
              fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.055),
          hintStyle: const TextStyle(color: FlickColors.muted),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: const BorderSide(color: FlickColors.line)),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide:
                  const BorderSide(color: FlickColors.lavender, width: 1.2)),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        dividerColor: FlickColors.line,
      );
}
