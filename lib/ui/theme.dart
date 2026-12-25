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
  final outline = BorderSide(
    color: light ? Wood.ink : const Color(0xFF8A6B49),
    width: 1.4,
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
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: sheet,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: light ? Wood.softInk : const Color(0xFFD9C6A8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        side: outline,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: sheet,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: heading.copyWith(fontSize: 25, height: 1.15),
      shape: RoundedRectangleBorder(
        side: outline,
        borderRadius: BorderRadius.circular(14),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: sheet,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: outline,
        borderRadius: BorderRadius.circular(12),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF4A2F1B),
      contentTextStyle: const TextStyle(fontSize: 15, color: Wood.cream),
      actionTextColor: const Color(0xFFF3C766),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: Wood.walnut.line, width: 1.5),
        borderRadius: BorderRadius.circular(10),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: const Color(0xFFF3C766),
      foregroundColor: Wood.ink,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Wood.ink, width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          side: outline,
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: soft,
      selectedColor: marked,
      side: outline,
      labelStyle: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: ink,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: accent,
      thumbColor: accent,
      inactiveTrackColor: accent.withValues(alpha: 0.24),
      trackHeight: 5,
    ),
    dividerTheme: DividerThemeData(
      color: ink.withValues(alpha: 0.16),
      space: 1,
      thickness: 1,
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.onSurfaceVariant,
      selectedColor: ink,
      selectedTileColor: marked.withValues(alpha: 0.55),
    ),
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.merge(heading),
      headlineSmall: text.headlineSmall?.merge(heading),
      titleLarge: text.titleLarge?.merge(heading),
      titleMedium: text.titleMedium?.merge(heading).copyWith(fontSize: 19),
    ),
  );
}
