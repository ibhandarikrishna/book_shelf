import 'package:material_ui/material_ui.dart';

import 'bookcase.dart';

/// Paper, ink and wood, to match the bookcase.
ThemeData bookShelfTheme(Brightness brightness) {
  final light = brightness == Brightness.light;
  final paper = light ? const Color(0xFFFBF5E6) : const Color(0xFF1D1712);
  final ink = light ? Wood.ink : const Color(0xFFF6E9D0);
  final accent = light ? const Color(0xFF7C3B14) : const Color(0xFFE9B878);
  final sheet = light ? const Color(0xFFFFFAEE) : const Color(0xFF2A2119);
  final soft = light ? const Color(0xFFF0E2C6) : const Color(0xFF3A2D21);
  final marked = light ? const Color(0xFFF1D58E) : const Color(0xFF6B4A22);
  final scheme =
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF8E5D34),
        brightness: brightness,
      ).copyWith(
        primary: accent,
        onPrimary: light ? const Color(0xFFFFF6E3) : Wood.ink,
        primaryContainer: marked,
        onPrimaryContainer: ink,
        secondaryContainer: marked,
        onSecondaryContainer: ink,
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: light
            ? const Color(0xFF5A4030)
            : const Color(0xFFD9C6A8),
        surfaceContainerLowest: sheet,
        surfaceContainerLow: sheet,
        surfaceContainer: sheet,
        surfaceContainerHigh: sheet,
        surfaceContainerHighest: soft,
      );
  final base = ThemeData(colorScheme: scheme, brightness: brightness);
  final heading = TextStyle(
    fontFamily: handFont,
    fontWeight: FontWeight.w400,
    letterSpacing: 0.4,
    color: ink,
  );
  const fieldShape = BorderRadius.all(Radius.circular(12));
  final text = base.textTheme;
  return base.copyWith(
    scaffoldBackgroundColor: paper,
    appBarTheme: AppBarTheme(
      backgroundColor: paper,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: heading.copyWith(fontSize: 24),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: soft,
      border: const OutlineInputBorder(
        borderRadius: fieldShape,
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: fieldShape,
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.merge(heading),
      headlineSmall: text.headlineSmall?.merge(heading),
      titleLarge: text.titleLarge?.merge(heading),
      titleMedium: text.titleMedium?.merge(heading).copyWith(fontSize: 19),
    ),
  );
}
