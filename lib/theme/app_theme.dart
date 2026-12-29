import 'package:material_ui/material_ui.dart';

import 'palette.dart';

/// The single New Year dark theme for all three roles.
abstract final class AppTheme {
  static const fontFamily = 'Rubik';

  static ThemeData build() {
    const scheme = ColorScheme.dark(
      primary: AppPalette.santaRed,
      onPrimary: AppPalette.snow,
      secondary: AppPalette.firGreen,
      onSecondary: AppPalette.snow,
      tertiary: AppPalette.gold,
      onTertiary: AppPalette.night,
      error: AppPalette.danger,
      onError: AppPalette.night,
      surface: AppPalette.nightSurface,
      onSurface: AppPalette.snow,
      onSurfaceVariant: AppPalette.snowMuted,
      outline: AppPalette.nightOutline,
      outlineVariant: AppPalette.nightOutline,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppPalette.night,
      fontFamily: fontFamily,
      extensions: const [FestiveColors.standard],
    );

    final text = base.textTheme.apply(
      bodyColor: AppPalette.snow,
      displayColor: AppPalette.snow,
      fontFamily: fontFamily,
    );

    return base.copyWith(
      textTheme: text.copyWith(
        displayLarge: text.displayLarge?.copyWith(fontWeight: FontWeight.w800),
        displayMedium: text.displayMedium?.copyWith(fontWeight: FontWeight.w800),
        headlineLarge: text.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
        headlineMedium: text.headlineMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w500),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppPalette.night,
        foregroundColor: AppPalette.snow,
        elevation: 0,
        centerTitle: true,
      ),
      cardTheme: CardThemeData(
        color: AppPalette.nightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppPalette.nightOutline),
        ),
        margin: const EdgeInsets.symmetric(vertical: 8),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 52),
          foregroundColor: AppPalette.snow,
          side: const BorderSide(color: AppPalette.nightOutline),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: fontFamily,
            fontWeight: FontWeight.w500,
            fontSize: 16,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppPalette.nightSurface,
        hintStyle: const TextStyle(color: AppPalette.snowMuted),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppPalette.nightOutline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppPalette.nightOutline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppPalette.santaRed, width: 2),
        ),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppPalette.nightSurface,
        contentTextStyle: TextStyle(color: AppPalette.snow),
        behavior: SnackBarBehavior.floating,
      ),
      dividerTheme: const DividerThemeData(color: AppPalette.nightOutline),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppPalette.gold,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppPalette.nightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppPalette.nightOutline),
        ),
      ),
    );
  }
}