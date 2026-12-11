import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Kumpulan gaya reusable untuk teks, card, tombol, dan input Thriftivy.
class AppStyles {
  AppStyles._();

  // Radius dan jarak standar agar tampilan konsisten
  static const double cardRadius = 18.0;
  static const double buttonRadius = 14.0;
  static const double inputRadius = 14.0;
  static const double badgeRadius = 999.0;

  // Gaya teks (Typography)
  static const TextStyle headlineLarge = TextStyle(
    fontSize: 24,
    fontWeight: FontWeight.w700,
    color: AppColors.darkBrown,
    letterSpacing: -0.3,
  );

  static const TextStyle titleLarge = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.darkBrown,
  );

  static const TextStyle titleMedium = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    color: AppColors.darkBrown,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: AppColors.darkBrown,
    height: 1.45,
  );

  static const TextStyle bodySmall = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: AppColors.brownMuted,
    height: 1.4,
  );

  static const TextStyle metricValue = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w700,
    color: AppColors.darkBrown,
  );

  static const TextStyle labelBadge = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.2,
  );

  // Dekorasi card dengan sudut membulat dan bayangan lembut
  static BoxDecoration cardDecoration({
    Color color = AppColors.pureWhite,
    Color borderColor = AppColors.warmBorder,
    double radius = cardRadius,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: 1),
      boxShadow: const [
        BoxShadow(
          color: AppColors.softShadow,
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    );
  }

  // Dekorasi card highlight dengan warna peach/cream
  static BoxDecoration highlightCardDecoration({
    double radius = cardRadius,
  }) {
    return BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppColors.cream, AppColors.peachLight],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: AppColors.peach, width: 1),
      boxShadow: const [
        BoxShadow(
          color: AppColors.softShadow,
          blurRadius: 14,
          offset: Offset(0, 6),
        ),
      ],
    );
  }

  // Gaya tombol utama (Coral Red)
  static ButtonStyle primaryButtonStyle({EdgeInsetsGeometry? padding}) {
    return ElevatedButton.styleFrom(
      backgroundColor: AppColors.coralRed,
      foregroundColor: AppColors.pureWhite,
      elevation: 0,
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // Gaya tombol sekunder (Outlined Dark Brown / Cream)
  static ButtonStyle secondaryButtonStyle({EdgeInsetsGeometry? padding}) {
    return OutlinedButton.styleFrom(
      foregroundColor: AppColors.darkBrown,
      backgroundColor: AppColors.offWhite,
      side: const BorderSide(color: AppColors.peach, width: 1.3),
      padding:
          padding ?? const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius),
      ),
      textStyle: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  // Gaya input field reusable untuk form pada tahap-tahap berikutnya
  static InputDecoration inputDecoration({
    required String label,
    String? hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.pureWhite,
      labelStyle: bodyMedium.copyWith(color: AppColors.brownMuted),
      hintStyle: bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputRadius),
        borderSide: const BorderSide(color: AppColors.warmBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputRadius),
        borderSide: const BorderSide(color: AppColors.warmBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputRadius),
        borderSide: const BorderSide(color: AppColors.coralRed, width: 1.5),
      ),
    );
  }
}
