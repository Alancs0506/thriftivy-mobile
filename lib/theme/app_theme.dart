import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_styles.dart';

/// Konfigurasi tema utama MaterialApp untuk aplikasi Thriftivy.
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.coralRed,
      brightness: Brightness.light,
      primary: AppColors.coralRed,
      onPrimary: AppColors.pureWhite,
      secondary: AppColors.peach,
      onSecondary: AppColors.darkBrown,
      surface: AppColors.offWhite,
      onSurface: AppColors.darkBrown,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.offWhite,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.offWhite,
        foregroundColor: AppColors.darkBrown,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppStyles.titleLarge,
      ),
      cardTheme: CardThemeData(
        color: AppColors.pureWhite,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppStyles.cardRadius),
          side: const BorderSide(color: AppColors.warmBorder),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: AppStyles.primaryButtonStyle(),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: AppStyles.secondaryButtonStyle(),
      ),
      textTheme: const TextTheme(
        headlineMedium: AppStyles.headlineLarge,
        titleLarge: AppStyles.titleLarge,
        titleMedium: AppStyles.titleMedium,
        bodyMedium: AppStyles.bodyMedium,
        bodySmall: AppStyles.bodySmall,
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.warmBorder,
        thickness: 1,
      ),
    );
  }
}
