import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Tema Material 3. El scheme se deriva de [AppColors.brand] con
/// `ColorScheme.fromSeed` y se fijan los colores clave de la guía de marca.
/// Tipografía: Montserrat (títulos, botones, navegación) y Roboto (textos),
/// empaquetadas como assets para funcionar sin Internet.
abstract final class AppTheme {
  static const titleFont = 'Montserrat';
  static const bodyFont = 'Roboto';

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isLight = brightness == Brightness.light;
    final base = ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      brightness: brightness,
    );
    final colorScheme = isLight
        ? base.copyWith(
            primary: AppColors.brand,
            onPrimary: Colors.white,
            secondary: AppColors.gold,
            onSecondary: Colors.black,
            surface: AppColors.cream,
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: Colors.white,
            primaryContainer: AppColors.lightBlue,
            onPrimaryContainer: AppColors.brand,
          )
        : base.copyWith(secondary: AppColors.gold, onSecondary: Colors.black);

    final textTheme = _textTheme(brightness, colorScheme);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      fontFamily: bodyFont,
      textTheme: textTheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: isLight ? AppColors.brand : colorScheme.surface,
        foregroundColor: isLight ? Colors.white : colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: isLight ? Colors.white : colorScheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: titleFont,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: isLight ? AppColors.brand : colorScheme.primary,
          side: const BorderSide(color: AppColors.gold),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: titleFont,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLowest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colorScheme.surfaceContainerLowest,
        indicatorColor: isLight
            ? AppColors.brand
            : colorScheme.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? (isLight ? Colors.white : colorScheme.onPrimaryContainer)
                : colorScheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: titleFont,
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  static TextTheme _textTheme(Brightness brightness, ColorScheme scheme) {
    final base =
        (brightness == Brightness.light
                ? Typography.material2021().black
                : Typography.material2021().white)
            .apply(
              fontFamily: bodyFont,
              bodyColor: scheme.onSurface,
              displayColor: scheme.onSurface,
            );
    TextStyle? title(TextStyle? s) =>
        s?.copyWith(fontFamily: titleFont, fontWeight: FontWeight.w700);
    TextStyle? label(TextStyle? s) =>
        s?.copyWith(fontFamily: titleFont, fontWeight: FontWeight.w600);
    return base.copyWith(
      displayLarge: title(base.displayLarge),
      displayMedium: title(base.displayMedium),
      displaySmall: title(base.displaySmall),
      headlineLarge: title(base.headlineLarge),
      headlineMedium: title(base.headlineMedium),
      headlineSmall: title(base.headlineSmall),
      titleLarge: title(base.titleLarge),
      titleMedium: label(base.titleMedium),
      titleSmall: label(base.titleSmall),
      labelLarge: label(base.labelLarge),
    );
  }
}
