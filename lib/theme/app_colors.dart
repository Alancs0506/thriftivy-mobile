import 'package:flutter/material.dart';

/// Palet warna terpusat untuk identitas visual Thriftivy.
/// Menggunakan nuansa hangat: peach, cream, off-white, coral red, dan dark brown.
class AppColors {
  AppColors._();

  // Warna utama identitas Thriftivy
  static const Color offWhite = Color(0xFFFFFBF7);
  static const Color cream = Color(0xFFFFF3E8);
  static const Color peach = Color(0xFFFFD8BE);
  static const Color peachLight = Color(0xFFFFE9DA);
  static const Color coralRed = Color(0xFFE86A58);
  static const Color coralRedDark = Color(0xFFC95140);
  static const Color darkBrown = Color(0xFF3E2723);
  static const Color brownMuted = Color(0xFF6D4C41);

  // Warna permukaan dan garis tepi
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color warmBorder = Color(0xFFF0DFD3);
  static const Color softShadow = Color(0x143E2723);

  // Warna status produk thrift (Available, Booked, Sold)
  static const Color statusAvailable = Color(0xFF2E7D5B);
  static const Color statusAvailableBg = Color(0xFFE8F5EE);

  static const Color statusBooked = Color(0xFFC87A19);
  static const Color statusBookedBg = Color(0xFFFFF4E1);

  static const Color statusSold = Color(0xFF755A55);
  static const Color statusSoldBg = Color(0xFFF2ECEA);
}
