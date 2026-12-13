import 'package:flutter/material.dart';
import '../models/booking.dart';
import '../theme/app_styles.dart';

/// Badge status booking yang menampilkan warna, ikon, dan teks status dengan jelas.
/// Active: hijau, Expired: abu-abu, Cancelled: merah, Converted: coral.
class BookingStatusBadge extends StatelessWidget {
  final BookingStatus status;

  const BookingStatusBadge({
    super.key,
    required this.status,
  });

  Color get _textColor => status.textColor;

  Color get _backgroundColor => status.backgroundColor;

  IconData get _icon {
    switch (status) {
      case BookingStatus.active:
        return Icons.schedule_rounded;
      case BookingStatus.expired:
        return Icons.timer_off_outlined;
      case BookingStatus.cancelled:
        return Icons.cancel_outlined;
      case BookingStatus.converted:
        return Icons.check_circle_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 13, color: _textColor),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: AppStyles.labelBadge.copyWith(color: _textColor),
          ),
        ],
      ),
    );
  }
}
