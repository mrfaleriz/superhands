import 'package:flutter/material.dart';

import 'superhands_colors.dart';
import 'superhands_spacing.dart';
import 'superhands_typography.dart';

/// Builds the shared stroke-free OLED [ThemeData] for Android and Windows.
abstract final class SuperHandsTheme {
  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: SuperHandsColors.accent,
      onPrimary: SuperHandsColors.onAccent,
      secondary: SuperHandsColors.accent,
      onSecondary: SuperHandsColors.onAccent,
      surface: SuperHandsColors.card,
      surfaceContainerHighest: SuperHandsColors.surfaceElevated,
      error: SuperHandsColors.error,
      onError: SuperHandsColors.background,
      outline: Colors.transparent,
      outlineVariant: Colors.transparent,
    );

    final roundedMedium = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
    );
    final roundedLarge = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
    );

    return ThemeData(
      brightness: Brightness.dark,
      fontFamily: SuperHandsTypography.fontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: SuperHandsColors.background,
      canvasColor: SuperHandsColors.background,
      dividerColor: Colors.transparent,
      splashFactory: InkSparkle.splashFactory,
      textTheme: SuperHandsTypography.textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: SuperHandsColors.background,
        foregroundColor: SuperHandsColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: SuperHandsColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: roundedLarge,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: SuperHandsColors.card,
        elevation: 0,
        shape: roundedLarge,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: SuperHandsColors.card,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusLarge),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SuperHandsColors.accent,
          foregroundColor: SuperHandsColors.onAccent,
          disabledBackgroundColor: SuperHandsColors.surfaceElevated,
          disabledForegroundColor: SuperHandsColors.textMuted,
          elevation: 0,
          minimumSize: const Size(
            SuperHandsSpacing.minTouchTarget,
            SuperHandsSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: SuperHandsSpacing.lg,
            vertical: SuperHandsSpacing.sm,
          ),
          textStyle: SuperHandsTypography.textTheme.labelLarge,
          shape: roundedMedium,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: SuperHandsColors.accent,
          minimumSize: const Size(
            SuperHandsSpacing.minTouchTarget,
            SuperHandsSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: SuperHandsSpacing.md,
            vertical: SuperHandsSpacing.sm,
          ),
          textStyle: SuperHandsTypography.textTheme.labelLarge,
          shape: roundedMedium,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            SuperHandsSpacing.minTouchTarget,
            SuperHandsSpacing.minTouchTarget,
          ),
          foregroundColor: SuperHandsColors.textPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SuperHandsColors.surfaceElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          borderSide: BorderSide.none,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          borderSide: BorderSide.none,
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusMedium),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: SuperHandsSpacing.md,
          vertical: SuperHandsSpacing.md,
        ),
        hintStyle: const TextStyle(
          fontFamily: SuperHandsTypography.fontFamily,
          fontSize: 16,
          color: SuperHandsColors.textMuted,
        ),
        labelStyle: const TextStyle(
          fontFamily: SuperHandsTypography.fontFamily,
          fontSize: 16,
          color: SuperHandsColors.textSecondary,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: SuperHandsColors.surfaceElevated,
        selectedColor: SuperHandsColors.accentSurface,
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(SuperHandsSpacing.radiusPill),
        ),
        labelStyle: const TextStyle(
          fontFamily: SuperHandsTypography.fontFamily,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: SuperHandsColors.textPrimary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: SuperHandsColors.surfaceElevated,
        contentTextStyle: SuperHandsTypography.textTheme.bodyLarge,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: roundedMedium,
      ),
      dividerTheme: const DividerThemeData(
        color: Colors.transparent,
        thickness: 0,
        space: 0,
      ),
    );
  }
}
